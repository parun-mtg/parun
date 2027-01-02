{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search.Sample and Parun.Play.Search's weighing of worlds: a
-- world sampled, what a seat remembers of the cards it has seen, and the pool
-- an opponent's cards are dealt from.
module Parun.SearchSampleSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.BotSpec as BotSpec
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Legality as Legality
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Search.Tree as Tree
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Zone as Zone

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  let viewer = S.alice
   in Spec.describe s "Search" $ do
        Spec.it s "CR 400.2 a sampled world looks the same to its viewer, its unseen cards dealt anew" $ do
          (gs, _) <- decision s registry
          worlds <- traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample Sample.known Sample.blank viewer gs) (S.seeded n))) [1 .. 8 :: Word.Word32]
          Foldable.for_ worlds $ \world -> do
            Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) gs)
            Spec.assertEqWith s "the opponent's unseen cards, as a whole" (List.sort (sources world (Sample.unseen Sample.blank viewer gs S.bob))) (List.sort (sources gs (Sample.unseen Sample.blank viewer gs S.bob)))
          Spec.assertBool s (Foldable.any (\world -> handOf world S.bob /= handOf gs S.bob) worlds) "some world deals the opponent another hand"

        Spec.it s "CR 708.5 / 406.3 an opponent's face-down spell and permanent, and their card exiled face down, look the same in a sampled world and are dealt anew" $ do
          (gs, _) <- decision s registry
          courser <- S.printingOf s registry "Centaur Courser"
          let (onField, g1) = S.addPermanent courser S.bob gs
              (exiled, g2) = S.addObjectIn Zone.Exile courser S.bob g1
              (spell, g3) = S.addObjectIn Zone.Stack courser S.bob g2
              facedDown reason = Map.adjust (\o -> o {Object.facing = Facing.faceDown reason})
              turned =
                g3
                  { GameState.objects = facedDown FaceDownReason.CastFaceDown spell (facedDown FaceDownReason.Manifested onField (Map.adjust (\o -> o {Object.exiledFaceDown = True}) exiled (GameState.objects g3))),
                    GameState.turn = (GameState.turn g3) {TurnRegisters.stack = [spell]}
                  }
          worlds <- traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample Sample.known Sample.blank viewer turned) (S.seeded n))) [1 .. 8 :: Word.Word32]
          Foldable.for_ worlds $ \world ->
            Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) turned)
          Foldable.for_ [("the spell", spell), ("the permanent", onField), ("the exiled card", exiled)] $ \(what, oid) ->
            Spec.assertBool s (Foldable.any (\world -> printingsOf world [oid] /= [courser]) worlds) (what <> " is another card in some world")
          Spec.assertEqWith s "each its own to the player who controls it" (List.intersect [spell, onField, exiled] (Sample.hidden S.bob turned S.bob)) [exiled]

        Spec.it s "CR 400.2 a sampled world has a trigger its viewer is not shown do nothing" $ do
          mountain <- S.printingOf s registry "Mountain"
          axe <- S.printingOf s registry "Lava Axe"
          ceremony <- S.printingOf s registry "Summitfest Closing Ceremony"
          let (_, holding) = S.addHandCard ceremony S.bob (S.landsFor mountain S.bob 5 (Setup.emptyGame S.bothPlayers))
              (spell, staged) = S.addHandCard axe S.bob holding
              gs = S.runPure S.identityAnswer staged (S.cast S.bob spell >> Engine.settleForPriority)
              instructions world = do
                oid <- TurnRegisters.stack (GameState.turn world)
                Just (Source.OfTrigger triggered) <- [fmap Object.source (Engine.Game.lookupObject oid world)]
                pure (Foldable.length (foldMap Mode.allEffects (Modal.modes (TriggeredAbility.modal (TriggeredAbilitySource.ability triggered)))))
          Foldable.for_ [(viewer, 0), (S.bob, 1)] $ \(pid, n) -> do
            world <- either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample Sample.known Sample.blank pid gs) (S.seeded 1))
            Spec.assertEqWith s "its instructions" (instructions world) [n]
            Spec.assertEqWith s "the view" (PlayerView.viewFor (Viewpoint.Seat pid) world) (PlayerView.viewFor (Viewpoint.Seat pid) gs)

        Spec.it s "a sampled world makes an opponent's secret choice of a subtype, a player or a number anew, unless its viewer was told it" $ do
          let secretOf world oid = fmap SecretChoice.choice (Event.secretChoiceOf Acquisition.Own oid world)
              answer :: Prompt.Prompt r -> r
              answer prompt = case prompt of
                Prompt.ChooseSubtype {} -> Subtype.Listed ListedSubtype.Goblin
                Prompt.ChooseOpponent {} -> S.carol
                Prompt.ChoosePlayer {} -> S.carol
                _ -> S.identityAnswer prompt
              entered name land lands start = do
                card <- S.printingOf s registry name
                basic <- S.printingOf s registry land
                let (spell, holding) = S.addHandCard card S.bob (S.landsFor basic S.bob lands start)
                    gs = S.runPure answer holding (S.cast S.bob spell >> Stack.resolveTop >> Engine.settleForPriority >> Stack.resolveTop)
                oid <- maybe (Spec.assertFailure s (name <> " is on the battlefield")) pure (Foldable.find (\x -> printingsOf gs [x] == [card]) (Set.toList (GameState.battlefield gs)))
                pure (oid, gs)
              chosenFor pid gs oid = do
                worlds <- sampledFor s Sample.known Sample.blank pid gs
                Foldable.for_ worlds $ \world ->
                  Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat pid) world) (PlayerView.viewFor (Viewpoint.Seat pid) gs)
                pure (Set.fromList (fmap (\world -> secretOf world oid) worlds))
              creatureTypes = fmap (Just . AnnouncedChoice.MkSubtype) [Subtype.Listed ListedSubtype.Human, Subtype.Listed ListedSubtype.Merfolk, Subtype.Listed ListedSubtype.Goblin]
          (killer, choosing) <- entered "A Killer Among Us" "Forest" 5 S.threePlayerGame
          told <- chosenFor viewer choosing killer
          Spec.assertEqWith s "A Killer Among Us, to an opponent" told (Set.fromList creatureTypes)
          own <- chosenFor S.bob choosing killer
          Spec.assertEqWith s "A Killer Among Us, to its chooser" own (Set.singleton (Just (AnnouncedChoice.MkSubtype (Subtype.Listed ListedSubtype.Goblin))))
          (watchedKiller, controlled) <- entered "A Killer Among Us" "Forest" 5 S.threePlayerGame {GameState.control = S.turnControl S.alice S.bob}
          watched <- chosenFor viewer controlled {GameState.control = Map.empty} watchedKiller
          Spec.assertEqWith s "CR 724.4 A Killer Among Us, to the player who controlled its chooser then" watched (Set.singleton (Just (AnnouncedChoice.MkSubtype (Subtype.Listed ListedSubtype.Goblin))))
          now <- chosenFor viewer choosing {GameState.control = S.turnControl S.alice S.bob} killer
          Spec.assertEqWith s "CR 724.4 and to the player who controls its chooser now" now (Set.singleton (Just (AnnouncedChoice.MkSubtype (Subtype.Listed ListedSubtype.Goblin))))
          (leonin, stalking) <- entered "Stalking Leonin" "Plains" 3 S.threePlayerGame
          stalked <- chosenFor viewer stalking leonin
          Spec.assertEqWith s "Stalking Leonin, either of its controller's opponents" stalked (Set.fromList (fmap (Just . AnnouncedChoice.MkPlayer) [S.alice, S.carol]))
          beast <- S.printingOf s registry "Six-y Beast"
          mountain <- S.printingOf s registry "Mountain"
          let (spell, holding) = S.addHandCard beast S.bob (S.landsFor mountain S.bob 4 (Setup.emptyGame S.bothPlayers))
              guessing :: Asked.Asked GameState.GameState r -> State.State (Maybe GameState.GameState) r
              guessing asked = do
                case Asked.prompt asked of
                  Prompt.ChooseNumber _ chooser _ _ _ _ _ | chooser == viewer -> State.put (Just (Asked.game asked))
                  _ -> pure ()
                pure (answer (Asked.prompt asked))
          asked <- maybe (Spec.assertFailure s "the opponent guesses") pure (State.execState (Engine.runGameAsked guessing holding (S.cast S.bob spell >> Stack.resolveTop)) Nothing)
          numbers <- fmap Set.unions (traverse (chosenFor viewer asked) (filter (\x -> printingsOf asked [x] == [beast]) (Map.keys (GameState.objects asked))))
          Spec.assertEqWith s "Six-y Beast's number as its opponent guesses, any from zero to six" numbers (Set.fromList (fmap (Just . AnnouncedChoice.MkNumber) [0 .. 6]))

        Spec.it s "a sampled world makes an opponent's secret pick of a face-down creature to become a Demon anew" $ do
          printings <- traverse (S.printingOf s registry) ["Plains", "Swamp", "Grizzly Bears", "The Good Time Sleuth"]
          case printings of
            [plains, swamp, bears, sleuth] -> do
              let (_, bearish) = S.addPermanent bears S.bob (S.landsFor swamp S.bob 1 (S.landsFor plains S.bob 4 (Setup.emptyGame S.bothPlayers)))
                  (spell, holding) = S.addHandCard sleuth S.bob bearish
                  gs = S.runPure S.identityAnswer holding (S.cast S.bob spell >> Stack.resolveTop >> Engine.settleForPriority >> Stack.resolveTop)
                  down = Set.filter (maybe False (Facing.isFaceDown . Object.facing) . flip Engine.Game.lookupObject gs) (GameState.battlefield gs)
                  marked = foldMap (foldMap (Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList) . ActiveReplacement.slots) . StoredEffects.replacements . GameState.stored
                  marksFor pid = do
                    worlds <- sampledFor s Sample.known Sample.blank pid gs
                    Foldable.for_ worlds $ \world ->
                      Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat pid) world) (PlayerView.viewFor (Viewpoint.Seat pid) gs)
                    pure (foldMap marked worlds)
              Spec.assertEqWith s "the Sleuth and the Bears" (Set.size down) 2
              told <- marksFor viewer
              Spec.assertEqWith s "either, to an opponent" told down
              own <- marksFor S.bob
              Spec.assertEqWith s "the one chosen, to its chooser" own (marked gs)
              Spec.assertEqWith s "which is one" (Set.size own) 1
            _ -> Spec.assertFailure s "four printings"

        Spec.it s "a sampled world writes an opponent's secret names anew, among those on offer and not yet revealed" $ do
          let named = CardName.MkCardName . Text.pack
              syx = named "Syx, Robot Overlord"
              (source, staged) = Engine.Game.freshObjectId (Setup.emptyGame S.bothPlayers)
              offered = fmap named ["Grizzly Bears", "Hill Giant", "Scryb Sprites", "Savannah Lions"]
              wrote name = Event.recordEvent (GameEvent.ChoseSecretly (ChoseSecretly.MkChoseSecretly (SecretChoice.MkSecretChoice S.bob source (AnnouncedChoice.MkName name)) (Set.singleton S.bob) (Set.fromList (fmap AnnouncedChoice.MkName offered))))
              listing = Map.adjust (\p -> p {Player.gameNotes = Map.singleton syx (Seq.singleton (DraftNote.Name (named "Grizzly Bears"))), Player.secretNotes = Map.singleton syx (Seq.singleton (DraftNote.Name (named "Hill Giant")))}) S.bob
              written = Foldable.foldl' (flip wrote) staged {GameState.players = listing (GameState.players staged)} (take 2 offered)
              secretFor pid = do
                worlds <- sampledFor s Sample.known Sample.blank pid written
                Foldable.for_ worlds $ \world ->
                  Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat pid) world) (PlayerView.viewFor (Viewpoint.Seat pid) written)
                pure (Set.fromList (fmap (foldMap (foldMap Foldable.toList . Player.secretNotes) . Map.lookup S.bob . GameState.players) worlds))
          told <- secretFor viewer
          Spec.assertEqWith s "any of the three, to an opponent" told (Set.fromList (fmap (pure . DraftNote.Name) (drop 1 offered)))
          own <- secretFor S.bob
          Spec.assertEqWith s "the one written, to its writer" own (Set.singleton [DraftNote.Name (named "Hill Giant")])

        Spec.it s "CR 315.7 / 702.106a a sampled world deals an opponent's face-down conspiracy, and the names its agenda chose, anew" $ do
          let printing = S.printingOf s registry
          favor <- printing "Brago's Favor"
          bond <- printing "Summoner's Bond"
          action <- printing "Immediate Action"
          backup <- printing "Backup Plan"
          bears <- printing "Grizzly Bears"
          courser <- printing "Centaur Courser"
          forest <- printing "Forest"
          let named = CardName.MkCardName . Text.pack
              names world x = foldMap (Foldable.fold . Map.lookup S.bob) (Engine.Game.choiceWithLastKnown Chosen.Names Acquisition.Own x world)
              stocked = Foldable.foldl' (\g card -> snd (S.addObjectIn Zone.Library card S.bob g)) (Setup.emptyGame S.bothPlayers) [bears, courser, forest]
              (oid, placed) = S.addObjectIn Zone.Command favor S.bob stocked
              hiding = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.HiddenAgenda, Object.chosen = (Object.chosen o) {ObjectChoices.names = Map.singleton Acquisition.Own (Map.singleton S.bob (Set.singleton (named "Raging Goblin")))}}) oid
              (bench, interned) = Foldable.foldl' (\(ids, g) card -> let (pid, g') = Engine.Game.intern card g in (Map.insert pid 1 ids, g')) (Map.empty, placed {GameState.objects = hiding (GameState.objects placed)}) [bond, backup]
              gs = interned {GameState.players = Map.adjust (\p -> p {Player.outsideTheGame = bench}) S.bob (GameState.players interned)}
              held world = (printingsOf world [oid], names world oid)
              dealt prior memory pid = do
                worlds <- sampledFor s prior memory pid gs
                Foldable.for_ worlds $ \world ->
                  Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat pid) world) (PlayerView.viewFor (Viewpoint.Seat pid) gs)
                pure (Set.fromList (fmap held worlds))
              kept = Set.singleton ([favor], Set.singleton (named "Raging Goblin"))
              either' card = [([card], Set.singleton (named "Grizzly Bears")), ([card], Set.singleton (named "Centaur Courser"))]
          fromList <- dealt Sample.known Sample.blank viewer
          Spec.assertEqWith s "their list known, it or the agenda in their sideboard, naming their nonland cards" fromList (Set.fromList (([bond], Set.fromList [named "Grizzly Bears", named "Centaur Courser"]) : either' favor))
          prior <- maybe (Spec.assertFailure s "a pool") pure (Sample.pooled (Command.concealableAmong (fmap (Just . Printing.card) [action, backup, courser])) (Seq.singleton (Just bears)))
          fromPool <- dealt prior Sample.blank viewer
          Spec.assertEqWith s "their list not known, any agenda, naming the cards that world deals them" fromPool (Set.singleton ([action], Set.singleton (named "Grizzly Bears")))
          toOwner <- dealt Sample.known Sample.blank S.bob
          Spec.assertEqWith s "its own to its controller" toOwner kept
          remembering <- dealt Sample.known Sample.blank {Sample.remembered = Map.singleton oid (S.bob, Zone.Command, favor)} viewer
          Spec.assertEqWith s "and to a viewer who saw it" remembering kept

        Spec.it s "a sampled world deals an opponent's secret commanders anew, each still their commander" $ do
          let printing = S.printingOf s registry
          isamaru <- printing "Isamaru, Hound of Konda"
          rograkh <- printing "Rograkh, Son of Rohgahh"
          edgar <- printing "Edgar Markov"
          bears <- printing "Grizzly Bears"
          let (one, g1) = S.addObjectIn Zone.Command isamaru S.bob (Setup.emptyGame S.bothPlayers)
              (two, g2) = S.addObjectIn Zone.Command rograkh S.bob g1
              gs = Commander.hideAll (Commander.promote two (Commander.promote one g2))
              dealt prior pid = do
                worlds <- sampledFor s prior Sample.blank pid gs
                Foldable.for_ worlds $ \world -> do
                  Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat pid) world) (PlayerView.viewFor (Viewpoint.Seat pid) gs)
                  Spec.assertEqWith s "both secret commanders" (Foldable.length (Commander.secretsOf S.bob world)) 2
                pure (Set.fromList (fmap (\world -> printingsOf world [one, two]) worlds))
          fromList <- dealt Sample.known viewer
          Spec.assertEqWith s "their list known, either way round" fromList (Set.fromList [[isamaru, rograkh], [rograkh, isamaru]])
          prior <- maybe (Spec.assertFailure s "a pool") pure (Sample.pooled (Command.concealableAmong (fmap (Just . Printing.card) [edgar, bears])) (Seq.singleton (Just bears)))
          fromPool <- dealt prior viewer
          Spec.assertEqWith s "their list not known, any card that can be a commander" fromPool (Set.singleton [Printing.ofCard (Printing.card edgar), Printing.ofCard (Printing.card edgar)])
          toOwner <- dealt Sample.known S.bob
          Spec.assertEqWith s "its own to its owner" toOwner (Set.singleton [isamaru, rograkh])

        Spec.it s "a meta's posterior moves to the deck playing a card the opponent showed, once they show it" $ do
          (bear, meta) <- bearsOrCoursers s registry
          after <- showing s registry (Map.member bear)
          Spec.assertEqWith s "the opponent's cards shown and unseen, their 20 once each" (Foldable.sum (Sample.seen Sample.blank viewer after S.bob) + Natural.length (Sample.unseen Sample.blank viewer after S.bob)) 20
          before <- showing s registry (\shown -> not (Map.null shown) && Map.notMember bear shown)
          let weights gs = fmap fst (Sample.posterior meta (Sample.seen Sample.blank viewer gs S.bob))
          Spec.assertEqWith s "the weights, only Forests shown" (weights before) (1 / 2 :| [1 / 2])
          Spec.assertEqWith s "the weights, a Grizzly Bears shown" (weights after) (0 :| [1])

        Spec.it s "CR 400.2 a world sampled from a meta looks the same to its viewer, an opponent's unseen cards dealt from a deck explaining what they showed" $ do
          (bear, meta) <- bearsOrCoursers s registry
          before <- showing s registry (\shown -> not (Map.null shown) && Map.notMember bear shown)
          after <- showing s registry (Map.member bear)
          let from decks gs = traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample (Sample.inferred [] decks) Sample.blank viewer gs) (S.seeded n))) [1 .. 8 :: Word.Word32]
              worlds = from meta
              bears = snd (NonEmpty.last meta)
              rest gs = Map.differenceWith (\k n -> if k > n then Just (k - n) else Nothing) (Deck.cards bears) (Sample.seen Sample.blank viewer gs S.bob)
          early <- worlds before
          late <- worlds after
          Foldable.for_
            ( do
                (gs, sampled) <- [(before, early), (after, late)]
                world <- sampled
                pure (world, gs)
            )
            $ \(world, gs) ->
              Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) gs)
          Foldable.for_ late $ \world -> do
            Spec.assertEqWith s "the opponent's unseen cards, the bears deck less what they showed" (List.sort (printingsOf world (Sample.unseen Sample.blank viewer after S.bob))) (Sample.spread (rest after))
          coursersOnly <- from (NonEmpty.head meta :| []) before
          Foldable.for_ coursersOnly $ \world ->
            Spec.assertEqWith s "the viewer's own unseen cards, as a whole, from a meta without their deck" (List.sort (sources world (Sample.unseen Sample.blank viewer before viewer))) (List.sort (sources before (Sample.unseen Sample.blank viewer before viewer)))
          courser <- S.printingOf s registry "Centaur Courser"
          Spec.assertBool s (Foldable.any (\world -> Foldable.elem courser (printingsOf world (Sample.unseen Sample.blank viewer before S.bob))) early) "some world, only Forests shown, deals the opponent a Centaur Courser"

        Spec.it s "a card the viewer saw bounced to its owner's hand keeps being dealt there" $ do
          (gs, _) <- decision s registry
          let theirs oid = fmap Object.owner (Engine.Game.lookupObject oid gs) == Just S.bob && not (Foldable.null (printingsOf gs [oid]))
          oid <- maybe (Spec.assertFailure s "the opponent has a card on the battlefield") pure (Foldable.find theirs (Set.toList (GameState.battlefield gs)))
          let bounced = S.runPure S.identityAnswer gs (Event.changeZone Settle.none oid Zone.Hand)
              returned = filter (\x -> Foldable.notElem x (handIds gs S.bob)) (handIds bounced S.bob)
              memory = Sample.remember viewer bounced (Sample.remember viewer gs Sample.blank)
              from remembered n = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample Sample.known remembered viewer bounced) (S.seeded n))
          remembering <- traverse (from memory) [1 .. 8 :: Word.Word32]
          Foldable.for_ remembering $ \world -> do
            Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) bounced)
            Spec.assertEqWith s "the card returned" (sources world returned) (sources bounced returned)
          forgetting <- traverse (from Sample.blank) [1 .. 8 :: Word.Word32]
          Spec.assertBool s (Foldable.any (\world -> sources world returned /= sources bounced returned) forgetting) "forgetting it, some world deals another card there"
          Spec.assertEqWith s "the opponent's cards seen, the bounced one still among them" (Sample.seen memory viewer bounced S.bob) (Sample.seen Sample.blank viewer gs S.bob)
          let shuffledIn = S.runPure S.identityAnswer bounced (Foldable.traverse_ (\o -> Event.changeZone Settle.none o Zone.Library) returned >> Event.shuffleLibrary S.bob)
              mixed = Sample.remember viewer shuffledIn memory
          Spec.assertEqWith s "CR 701.24a put into the library and shuffled, it is no longer followed" (Sample.pinned mixed viewer shuffledIn S.bob) []
          Spec.assertEqWith s "CR 701.24a and still counts among the opponent's cards" (Sample.seen mixed viewer shuffledIn S.bob) (Sample.seen Sample.blank viewer gs S.bob)

        Spec.it s "CR 701.24a a card the viewer saw revealed and shuffled into its owner's library still counts among theirs, for the meta's posterior and the deal" $ do
          (bear, meta) <- bearsOrCoursers s registry
          before <- showing s registry (\shown -> not (Map.null shown) && Map.notMember bear shown)
          let library = Foldable.toList (Map.findWithDefault mempty S.bob (GameState.library before))
          oid <- maybe (Spec.assertFailure s "a Grizzly Bears in the opponent's library") pure (Foldable.find (\o -> printingsOf before [o] == [bear]) library)
          let revealed = S.runPure S.identityAnswer before (Event.reveal RevealCause.Ordinary S.bob oid)
              shuffled = S.runPure S.identityAnswer revealed (Event.shuffleLibrary S.bob)
              memory = Sample.remember viewer shuffled (Sample.remember viewer revealed (Sample.remember viewer before Sample.blank))
              weights remembered = fmap fst (Sample.posterior meta (Sample.seen remembered viewer shuffled S.bob))
              bears = snd (NonEmpty.last meta)
              rest = Map.differenceWith (\k n -> if k > n then Just (k - n) else Nothing) (Deck.cards bears) (Sample.seen memory viewer shuffled S.bob)
          Spec.assertBool s (Map.notMember oid (GameState.objects shuffled)) "the shuffle re-mints the card revealed"
          Spec.assertEqWith s "the Grizzly Bears, loose among the opponent's" (Map.lookup S.bob (Sample.loose memory)) (Just (Map.singleton bear 1))
          Spec.assertEqWith s "the weights, remembering it" (weights memory) (0 :| [1])
          Spec.assertEqWith s "the weights, forgetting it" (weights Sample.blank) (1 / 2 :| [1 / 2])
          worlds <- traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample (Sample.inferred [] meta) memory viewer shuffled) (S.seeded n))) [1 .. 8 :: Word.Word32]
          Foldable.for_ worlds $ \world ->
            Spec.assertEqWith s "the opponent's unseen cards, the bears deck less what they showed, the Grizzly Bears dealt among them" (List.sort (printingsOf world (Sample.unseen memory viewer shuffled S.bob))) (List.sort (bear : Sample.spread rest))
          let library' = Foldable.toList (Map.findWithDefault mempty S.bob (GameState.library shuffled))
          again <- maybe (Spec.assertFailure s "a Grizzly Bears in the shuffled library") pure (Foldable.find (\o -> printingsOf shuffled [o] == [bear]) library')
          let shownAgain = S.runPure S.identityAnswer shuffled (Event.reveal RevealCause.Ordinary S.bob again)
              recalled = Sample.remember viewer shownAgain memory
          Spec.assertEqWith s "a Grizzly Bears shown again, counted once" (Sample.seen recalled viewer shownAgain S.bob) (Sample.seen memory viewer shuffled S.bob)
          top <- maybe (Spec.assertFailure s "a card atop the viewer's library") pure (Maybe.listToMaybe (Foldable.toList (Map.findWithDefault mempty viewer (GameState.library before))))
          let ownShown = S.runPure S.identityAnswer before (Event.reveal RevealCause.Ordinary viewer top)
              ownShuffled = S.runPure S.identityAnswer ownShown (Event.shuffleLibrary viewer)
              drew = S.runPure S.identityAnswer ownShuffled (Event.drawCard Settle.none viewer)
              shownMemory = Sample.remember viewer ownShown (Sample.remember viewer before Sample.blank)
              shuffledMemory = Sample.remember viewer ownShuffled shownMemory
              looseOf remembered =
                Foldable.sum
                  ( do
                      printing <- printingsOf before [top]
                      Foldable.toList (Map.lookup printing (Map.findWithDefault Map.empty viewer (Sample.loose remembered)))
                  )
          Spec.assertEqWith s "the viewer's own card, drawn once shuffled atop its library, loosened then taken back" (looseOf shuffledMemory - looseOf shownMemory, looseOf shuffledMemory - looseOf (Sample.remember viewer drew shuffledMemory)) (1, 1)

        Spec.it s "each player's memory is brought up to the game before a prompt is answered, from nothing once the log no longer extends what it read" $ do
          (gs, memories) <- recalling s registry
          Spec.assertEqWith s "the log read, for each player" (fmap Sample.logged memories) (Map.fromList (fmap (\pid -> (pid, Seq.length (Sample.logOf gs))) (Map.keys (GameState.players gs))))
          hiddenCard <- maybe (Spec.assertFailure s "a card in the opponent's library") pure (Maybe.listToMaybe (Sample.hidden viewer gs S.bob))
          let stale = Sample.blank {Sample.remembered = Map.fromList (fmap (\printing -> (hiddenCard, (S.bob, Zone.Library, printing))) (printingsOf gs [hiddenCard])), Sample.logged = 1, Sample.lastRead = Nothing}
          Spec.assertEqWith s "a memory of a log this game's does not extend, brought up to it, read from nothing" (Sample.remember viewer gs stale) (Sample.remember viewer gs Sample.blank)

        Spec.it s "an opponent's pass in their main phase, a land played and two untapped, weighs worlds dealing them a Grizzly Bears to cast less" $
          fewerBears s registry 10 (\past action -> action == Action.Pass && landPlayed past && Foldable.length (untappedLands past) >= 2) False

        Spec.it s "an opponent's cast in their main phase, a land played, weighs worlds dealing them another Grizzly Bears to cast less, the card cast theirs in every one" $
          fewerBears s registry 11 (\past action -> case action of Action.Cast {} -> landPlayed past; _ -> False) True

-- Seat 1's first priority decision with a choice from turn 3 on, in a seeded
-- game of the bears decks, the random bot in both seats: the game as asked
-- and the menu offered.
decision :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, [Action.Action])
decision s registry = capturing s registry 5 "a decision" $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction decider pid menu
    | pid == S.alice && Choices.searchable asked decider pid (Choices.options Visibility.Visible pid (Asked.game asked) menu) -> Just (Asked.game asked, menu)
  _ -> Nothing

-- The first prompt from turn 3 on that `found` takes, in a game of the bears
-- decks from `seed`, the random bot in both seats answering everything else.
capturing :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Word.Word32 -> String -> (forall r. Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, x)) -> m (GameState.GameState, x)
capturing s registry seed what found = do
  decks <- fmap snd <$> BotSpec.bears s registry
  capturingIn s decks seed what found

-- 'capturing' in a game of these decks.
capturingIn :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> NonEmpty.NonEmpty Deck.Deck -> Word.Word32 -> String -> (forall r. Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, x)) -> m (GameState.GameState, x)
capturingIn s decks seed what found =
  let lifted :: Registry.Registry (State.StateT (Maybe (GameState.GameState, x)) m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      capture :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play (State.StateT (Maybe (GameState.GameState, x)) m))
      capture = Answerer.MkAnswerer $ \asked -> case found asked of
        Just taken
          | TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) >= 3 -> do
              Game.underneath (State.put (Just taken))
              Game.stop (Text.pack "found")
        _ -> Answerer.unwrap (Game.bot lifted) asked
   in do
        (_, taken) <- State.runStateT (Game.run Program.foldProgramM lifted GameSettings.plain Limits.standard [] (Map.fromList [(Command.idOf 1, capture), (Command.idOf 2, capture)]) (S.seeded seed) Map.empty Nothing (Command.seated 1 decks)) Nothing
        maybe (Spec.assertFailure s ("no " <> what <> " from turn 3 on")) pure taken

-- That the plays `afterPlay` finds from `seed` of those `taken` weigh the worlds of the
-- opponent holding fewer Grizzly Bears, as do the worlds 'Search.worlds'
-- deals weighing them, and, where `kept`, weigh no world 0, as the same
-- plays naming an object their menu does not offer weigh each.
fewerBears :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Word.Word32 -> (GameState.GameState -> Action.Action -> Bool) -> Bool -> m ()
fewerBears s registry seed taken kept =
  let viewer = S.alice
   in do
        (gs, plays) <- afterPlay s registry seed taken
        bear <- S.printingOf s registry "Grizzly Bears"
        let played :: (Stack.HasCallStack) => Game.Play m a -> Word.Word32 -> m a
            played act n = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT act (S.seeded n))
            heldBears world = toRational (Foldable.length (filter (== bear) (printingsOf world (filter (\x -> Foldable.elem x (handIds gs S.bob)) (Sample.unseen Sample.blank viewer gs S.bob)))))
            mean weighed = Foldable.sum (fmap (\(w, world) -> w * heldBears world) weighed) / Foldable.sum (fmap fst weighed)
        candidates <- traverse (played (Sample.sample Sample.known Sample.blank viewer gs)) [1 .. 32]
        unweighed <- traverse (\(world, n) -> fmap (\w -> (w, world)) (played (Search.plausibility Sample.known Sample.blank viewer [] gs world) n)) (zip candidates [1 ..])
        weighed <- traverse (\(world, n) -> fmap (\w -> (w, world)) (played (Search.plausibility Sample.known Sample.blank viewer plays gs world) n)) (zip candidates [1 ..])
        Spec.assertEqWith s "every weight, no play watched" (fmap fst unweighed) (1 <$ candidates)
        Monad.when kept $ do
          Spec.assertBool s (Foldable.all ((> 0) . fst) weighed) ("every world weighed above 0: " <> show (fmap (fromRational . fst) weighed :: [Double]))
          let unoffered = fmap (\(pid, past, action) -> (pid, past, Identity.runIdentity (ObjectIds.action (const (pure Tree.unseenSlot)) action))) plays
          never <- traverse (\(world, n) -> played (Search.plausibility Sample.known Sample.blank viewer unoffered gs world) n) (zip candidates [1 ..])
          Spec.assertEqWith s "every weight, each play's action naming an object its menu does not offer" never (0 <$ candidates)
        Spec.assertBool s (mean weighed < mean unweighed) ("the Grizzly Bears held, weighed by the play (" <> show (fromRational (mean weighed) :: Double) <> ") fewer than not (" <> show (fromRational (mean unweighed) :: Double) <> ")")
        let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 0, SearchBudget.prompts = 0, SearchBudget.candidates = 32, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
            dealt watched = played (Search.worlds budget Sample.known Sample.blank watched viewer gs >>= Monad.replicateM 200) 1
        inferring <- dealt plays
        blind <- dealt []
        Spec.assertBool s (mean (fmap ((,) 1) inferring) < mean (fmap ((,) 1) blind)) ("the Grizzly Bears held in the worlds dealt, weighing the play (" <> show (fromRational (mean (fmap ((,) 1) inferring)) :: Double) <> ") fewer than not (" <> show (fromRational (mean (fmap ((,) 1) blind)) :: Double) <> ")")

-- Seat 1's first priority decision with a choice from turn 3 on, in a game
-- of the bears decks from `seed` watched by Search.watching, the random bot
-- in both seats, once seat 2 has taken an action in their own main phase
-- with the stack empty that `taken` picks, given the game as they were
-- asked, and still holds a card they held then: the game as asked and the
-- plays kept that are such.
afterPlay :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Word.Word32 -> (GameState.GameState -> Action.Action -> Bool) -> m (GameState.GameState, [Search.Watched])
afterPlay s registry seed taken =
  let lifted :: Registry.Registry (State.StateT ([Search.Watched], Maybe (GameState.GameState, [Search.Watched])) m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      informative gs play@(pid, past, action) =
        let turn = GameState.turn past
         in pid == S.bob
              && taken past action
              && TurnRegisters.activePlayer turn == pid
              && Foldable.elem (TurnRegisters.phase turn) [Phase.PrecombatMain, Phase.PostcombatMain]
              && Foldable.null (TurnRegisters.stack turn)
              && not (Search.stale gs play)
      capture :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play (State.StateT ([Search.Watched], Maybe (GameState.GameState, [Search.Watched])) m))
      capture = Answerer.MkAnswerer $ \asked -> do
        (plays, _) <- Game.underneath State.get
        case Asked.prompt asked of
          Prompt.ChooseAction decider pid menu
            | pid == S.alice,
              Choices.searchable asked decider pid (Choices.options Visibility.Visible pid (Asked.game asked) menu),
              TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) >= 3,
              Foldable.any (informative (Asked.game asked)) plays -> do
                Game.underneath (State.put (plays, Just (Asked.game asked, filter (informative (Asked.game asked)) plays)))
                Game.stop (Text.pack "found")
          _ -> Answerer.unwrap (Game.bot lifted) asked
   in do
        decks <- fmap snd <$> BotSpec.bears s registry
        (_, (_, found)) <- State.runStateT (Game.run Program.foldProgramM lifted GameSettings.plain Limits.standard [Search.watching (\f -> State.modify' (\(plays, found) -> let kept = f plays in seq kept (kept, found)))] (Map.fromList [(Command.idOf 1, capture), (Command.idOf 2, capture)]) (S.seeded seed) Map.empty Nothing (Command.seated 1 decks)) ([], Nothing)
        maybe (Spec.assertFailure s "no decision after an informative play") pure found

-- Seat 1's first priority decision from turn 3 on, in a game of the bears
-- decks from seed 5 watched by Sample.remembering, the random bot in both
-- seats: the game as asked and the memories kept then.
recalling :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, Map.Map PlayerId.PlayerId Sample.Memory)
recalling s registry =
  let lifted :: Registry.Registry (State.StateT (Map.Map PlayerId.PlayerId Sample.Memory, Maybe (GameState.GameState, Map.Map PlayerId.PlayerId Sample.Memory)) m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      capture :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play (State.StateT (Map.Map PlayerId.PlayerId Sample.Memory, Maybe (GameState.GameState, Map.Map PlayerId.PlayerId Sample.Memory)) m))
      capture = Answerer.MkAnswerer $ \asked -> do
        (memories, _) <- Game.underneath State.get
        case Asked.prompt asked of
          Prompt.ChooseAction _ pid _
            | pid == S.alice,
              TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) >= 3 -> do
                Game.underneath (State.put (memories, Just (Asked.game asked, memories)))
                Game.stop (Text.pack "found")
          _ -> Answerer.unwrap (Game.bot lifted) asked
   in do
        decks <- fmap snd <$> BotSpec.bears s registry
        (_, (_, taken)) <- State.runStateT (Game.run Program.foldProgramM lifted GameSettings.plain Limits.standard [Sample.remembering (\f -> State.modify' (\(memories, taken) -> let kept = f memories in seq kept (kept, taken)))] (Map.fromList [(Command.idOf 1, capture), (Command.idOf 2, capture)]) (S.seeded 5) Map.empty Nothing (Command.seated 1 decks)) (Map.empty, Nothing)
        maybe (Spec.assertFailure s "no decision from turn 3 on") pure taken

-- Whether seat 2 has played a land this turn, so none in their hand is
-- offered.
landPlayed :: GameState.GameState -> Bool
landPlayed gs = Map.findWithDefault 0 S.bob (GameState.landsPlayed gs) >= 1

-- The untapped lands seat 2 controls.
untappedLands :: GameState.GameState -> [ObjectId.ObjectId]
untappedLands gs =
  filter (\oid -> (Projection.View.controllerOf oid gs == Just S.bob) && Set.member CardType.Land (ProjectedCharacteristics.cardTypes (Projection.project oid gs)) && (fmap Object.tapped (Engine.Game.lookupObject oid gs) == Just TapState.Untapped)) (Set.toList (GameState.battlefield gs))

-- The ids in a player's hand.
handIds :: GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
handIds gs pid = Foldable.toList (Map.findWithDefault mempty pid (GameState.hand gs))

-- A meta of two decks with even shares, 12 Centaur Courser and 12 Grizzly
-- Bears each beside 8 Forest, the bears deck the opponent's in 'capturing';
-- and the Grizzly Bears.
bearsOrCoursers :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Printing.Printing, NonEmpty.NonEmpty (Natural.Type.Natural, Deck.Deck))
bearsOrCoursers s registry = do
  bear <- S.printingOf s registry "Grizzly Bears"
  courser <- S.printingOf s registry "Centaur Courser"
  forest <- S.printingOf s registry "Forest"
  let deck creature = Deck.fromCards (Map.fromList [(creature, 12), (forest, 8)])
  pure (bear, (1, deck courser) :| [(1, deck bear)])

-- The search bot's priors read off a format's pool: the legality table is
-- read from disk.
poolSpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
poolSpec dataRoot s registry =
  let viewer = S.alice
   in Spec.describe s "Search pool" $ do
        Spec.it s "CR 400.2 parun play's search bot deals an opponent's unseen cards from the game's format's pool, or the pool named, their list not known" $ do
          (gs, _) <- decision s registry
          courser <- S.printingOf s registry "Centaur Courser"
          shahrazad <- S.printingOf s registry "Shahrazad"
          vintage <- either (Spec.assertFailure s . Text.unpack) pure =<< Legality.shipped dataRoot (Text.pack "vintage")
          let pool = S.fixtureRegistry (fmap Printing.card [courser, shahrazad])
              dealtBy options format = do
                prior <- Command.priorOf dataRoot pool options format
                traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample prior Sample.blank viewer gs) (S.seeded n))) [1 .. 8 :: Word.Word32]
              theirs world = printingsOf world (Sample.unseen Sample.blank viewer gs S.bob)
          casual <- dealtBy PlayOptions.none Nothing
          Foldable.for_ casual $ \world -> do
            Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) gs)
            Spec.assertEqWith s "the viewer's own unseen cards, as a whole" (List.sort (sources world (Sample.unseen Sample.blank viewer gs viewer))) (List.sort (sources gs (Sample.unseen Sample.blank viewer gs viewer)))
          Spec.assertEqWith s "the opponent's unseen cards, no format, from every card" (Set.fromList (foldMap theirs casual)) (Set.fromList [courser, shahrazad])
          underVintage <- dealtBy PlayOptions.none (Just vintage)
          Spec.assertEqWith s "the opponent's unseen cards, under vintage, which bans Shahrazad" (Set.fromList (foldMap theirs underVintage)) (Set.singleton courser)
          oldSchool <- dealtBy PlayOptions.none {PlayOptions.pool = Just (Text.pack "oldschool")} (Just vintage)
          Spec.assertEqWith s "the opponent's unseen cards, old school's pool named, which lacks Centaur Courser" (Set.fromList (foldMap theirs oldSchool)) (Set.singleton shahrazad)

        Spec.it s "CR 108.2a a pool holds no card a library cannot, nontraditional, an Attraction, a Contraption or a conspiracy, and no synthetic card" $ do
          cards <- traverse (fmap Printing.card . S.printingOf s registry) ["Centaur Courser", "Agyrem", "Bumper Cars", "Arms Depot", "Backup Plan", "Synthetic Ability Audit"]
          found <- Command.poolOf (pure (Left (Text.pack "no pool, so no table"))) Nothing (fmap Right cards)
          Spec.assertEqWith s "the pool" (fmap (fmap (Face.name . Card.combined . Printing.card) . Maybe.catMaybes . Foldable.toList) found) (Right [CardName.MkCardName (Text.pack "Centaur Courser")])

-- Worlds sampled for a player from sixteen seeds.
sampledFor :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Sample.Prior -> Sample.Memory -> PlayerId.PlayerId -> GameState.GameState -> m [GameState.GameState]
sampledFor s prior memory pid gs = traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Sample.sample prior memory pid gs) (S.seeded n))) [1 .. 16 :: Word.Word32]

-- Seat 1's first priority decision with a choice from turn 3 on, in
-- 'capturing''s game, at which seat 2 shows cards `shown` takes.
showing :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> (Map.Map Printing.Printing Natural.Type.Natural -> Bool) -> m GameState.GameState
showing s registry shown =
  let found :: Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, ())
      found asked = case Asked.prompt asked of
        Prompt.ChooseAction decider pid menu
          | pid == S.alice && Choices.searchable asked decider pid (Choices.options Visibility.Visible pid (Asked.game asked) menu) && shown (Sample.seen Sample.blank S.alice (Asked.game asked) S.bob) -> Just (Asked.game asked, ())
        _ -> Nothing
   in fmap fst (capturing s registry 5 "a decision" found)

-- The printings behind objects.
printingsOf :: GameState.GameState -> [ObjectId.ObjectId] -> [Printing.Printing]
printingsOf gs oids = do
  oid <- oids
  object <- Foldable.toList (Engine.Game.lookupObject oid gs)
  Source.OfCard pid <- [Object.source object]
  Foldable.toList (Engine.Game.printingOf pid gs)

-- The cards behind objects.
sources :: GameState.GameState -> [ObjectId.ObjectId] -> [Source.Source]
sources gs = foldMap (foldMap (pure . Object.source) . (\x -> Engine.Game.lookupObject x gs))

-- A player's hand, the card behind each object in order.
handOf :: GameState.GameState -> PlayerId.PlayerId -> [Source.Source]
handOf gs pid = sources gs (Foldable.toList (Map.findWithDefault mempty pid (GameState.hand gs)))
