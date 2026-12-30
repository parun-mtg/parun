{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search, Parun.Play.Polarity, Parun.Engine.Engine.resumePriority and
-- Parun.Engine.Engine.resumeTurnBasedAction: a sampled world, a restarted
-- priority decision or combat declaration, and playouts of one decision.
module Parun.SearchSpec where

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
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Modal as Engine.Modal
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Legality as Legality
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Polarity as Polarity
import qualified Parun.Play.Search as Search
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Features as Features
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Polarity as Polarity.Type
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  let viewer = S.alice
   in Spec.describe s "Search" $ do
        Spec.it s "CR 400.2 a sampled world looks the same to its viewer, its unseen cards dealt anew" $ do
          (gs, _) <- decision s registry
          worlds <- traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.sample Search.known Search.blank viewer gs) (S.seeded n))) [1 .. 8 :: Word.Word32]
          Foldable.for_ worlds $ \world -> do
            Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) gs)
            Spec.assertEqWith s "the opponent's unseen cards, as a whole" (List.sort (sources world (Search.unseen Search.blank viewer gs S.bob))) (List.sort (sources gs (Search.unseen Search.blank viewer gs S.bob)))
          Spec.assertBool s (Foldable.any (\world -> handOf world S.bob /= handOf gs S.bob) worlds) "some world deals the opponent another hand"

        Spec.it s "a meta's posterior moves to the deck playing a card the opponent showed, once they show it" $ do
          (bear, meta) <- bearsOrCoursers s registry
          after <- showing s registry (Map.member bear)
          Spec.assertEqWith s "the opponent's cards shown and unseen, their 20 once each" (Foldable.sum (Search.seen Search.blank viewer after S.bob) + Natural.length (Search.unseen Search.blank viewer after S.bob)) 20
          before <- showing s registry (\shown -> not (Map.null shown) && Map.notMember bear shown)
          let weights gs = fmap fst (Search.posterior meta (Search.seen Search.blank viewer gs S.bob))
          Spec.assertEqWith s "the weights, only Forests shown" (weights before) (1 / 2 :| [1 / 2])
          Spec.assertEqWith s "the weights, a Grizzly Bears shown" (weights after) (0 :| [1])

        Spec.it s "CR 400.2 a world sampled from a meta looks the same to its viewer, an opponent's unseen cards dealt from a deck explaining what they showed" $ do
          (bear, meta) <- bearsOrCoursers s registry
          before <- showing s registry (\shown -> not (Map.null shown) && Map.notMember bear shown)
          after <- showing s registry (Map.member bear)
          let from decks gs = traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.sample (Search.inferred decks) Search.blank viewer gs) (S.seeded n))) [1 .. 8 :: Word.Word32]
              worlds = from meta
              bears = snd (NonEmpty.last meta)
              rest gs = Map.differenceWith (\k n -> if k > n then Just (k - n) else Nothing) (Deck.cards bears) (Search.seen Search.blank viewer gs S.bob)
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
            Spec.assertEqWith s "the opponent's unseen cards, the bears deck less what they showed" (List.sort (printingsOf world (Search.unseen Search.blank viewer after S.bob))) (Search.spread (rest after))
          coursersOnly <- from (NonEmpty.head meta :| []) before
          Foldable.for_ coursersOnly $ \world ->
            Spec.assertEqWith s "the viewer's own unseen cards, as a whole, from a meta without their deck" (List.sort (sources world (Search.unseen Search.blank viewer before viewer))) (List.sort (sources before (Search.unseen Search.blank viewer before viewer)))
          courser <- S.printingOf s registry "Centaur Courser"
          Spec.assertBool s (Foldable.any (\world -> Foldable.elem courser (printingsOf world (Search.unseen Search.blank viewer before S.bob))) early) "some world, only Forests shown, deals the opponent a Centaur Courser"

        Spec.it s "a card the viewer saw bounced to its owner's hand keeps being dealt there" $ do
          (gs, _) <- decision s registry
          let theirs oid = fmap Object.owner (Engine.Game.lookupObject oid gs) == Just S.bob && not (Foldable.null (printingsOf gs [oid]))
          oid <- maybe (Spec.assertFailure s "the opponent has a card on the battlefield") pure (Foldable.find theirs (Set.toList (GameState.battlefield gs)))
          let bounced = S.runPure S.identityAnswer gs (Event.changeZone Settle.none oid Zone.Hand)
              returned = filter (\x -> Foldable.notElem x (handIds gs S.bob)) (handIds bounced S.bob)
              memory = Search.remember viewer bounced (Search.remember viewer gs Search.blank)
              from remembered n = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.sample Search.known remembered viewer bounced) (S.seeded n))
          remembering <- traverse (from memory) [1 .. 8 :: Word.Word32]
          Foldable.for_ remembering $ \world -> do
            Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) bounced)
            Spec.assertEqWith s "the card returned" (sources world returned) (sources bounced returned)
          forgetting <- traverse (from Search.blank) [1 .. 8 :: Word.Word32]
          Spec.assertBool s (Foldable.any (\world -> sources world returned /= sources bounced returned) forgetting) "forgetting it, some world deals another card there"
          Spec.assertEqWith s "the opponent's cards seen, the bounced one still among them" (Search.seen memory viewer bounced S.bob) (Search.seen Search.blank viewer gs S.bob)
          let shuffledIn = S.runPure S.identityAnswer bounced (Foldable.traverse_ (\o -> Event.changeZone Settle.none o Zone.Library) returned >> Event.shuffleLibrary S.bob)
              mixed = Search.remember viewer shuffledIn memory
          Spec.assertEqWith s "CR 701.24a put into the library and shuffled, it is no longer followed" (Search.pinned mixed viewer shuffledIn S.bob) []
          Spec.assertEqWith s "CR 701.24a and still counts among the opponent's cards" (Search.seen mixed viewer shuffledIn S.bob) (Search.seen Search.blank viewer gs S.bob)

        Spec.it s "CR 701.24a a card the viewer saw revealed and shuffled into its owner's library still counts among theirs, for the meta's posterior and the deal" $ do
          (bear, meta) <- bearsOrCoursers s registry
          before <- showing s registry (\shown -> not (Map.null shown) && Map.notMember bear shown)
          let library = Foldable.toList (Map.findWithDefault mempty S.bob (GameState.library before))
          oid <- maybe (Spec.assertFailure s "a Grizzly Bears in the opponent's library") pure (Foldable.find (\o -> printingsOf before [o] == [bear]) library)
          let revealed = S.runPure S.identityAnswer before (Event.reveal RevealCause.Ordinary S.bob oid)
              shuffled = S.runPure S.identityAnswer revealed (Event.shuffleLibrary S.bob)
              memory = Search.remember viewer shuffled (Search.remember viewer revealed (Search.remember viewer before Search.blank))
              weights remembered = fmap fst (Search.posterior meta (Search.seen remembered viewer shuffled S.bob))
              bears = snd (NonEmpty.last meta)
              rest = Map.differenceWith (\k n -> if k > n then Just (k - n) else Nothing) (Deck.cards bears) (Search.seen memory viewer shuffled S.bob)
          Spec.assertBool s (Map.notMember oid (GameState.objects shuffled)) "the shuffle re-mints the card revealed"
          Spec.assertEqWith s "the Grizzly Bears, loose among the opponent's" (Map.lookup S.bob (Search.loose memory)) (Just (Map.singleton bear 1))
          Spec.assertEqWith s "the weights, remembering it" (weights memory) (0 :| [1])
          Spec.assertEqWith s "the weights, forgetting it" (weights Search.blank) (1 / 2 :| [1 / 2])
          worlds <- traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.sample (Search.inferred meta) memory viewer shuffled) (S.seeded n))) [1 .. 8 :: Word.Word32]
          Foldable.for_ worlds $ \world ->
            Spec.assertEqWith s "the opponent's unseen cards, the bears deck less what they showed, the Grizzly Bears dealt among them" (List.sort (printingsOf world (Search.unseen memory viewer shuffled S.bob))) (List.sort (bear : Search.spread rest))
          let library' = Foldable.toList (Map.findWithDefault mempty S.bob (GameState.library shuffled))
          again <- maybe (Spec.assertFailure s "a Grizzly Bears in the shuffled library") pure (Foldable.find (\o -> printingsOf shuffled [o] == [bear]) library')
          let shownAgain = S.runPure S.identityAnswer shuffled (Event.reveal RevealCause.Ordinary S.bob again)
              recalled = Search.remember viewer shownAgain memory
          Spec.assertEqWith s "a Grizzly Bears shown again, counted once" (Search.seen recalled viewer shownAgain S.bob) (Search.seen memory viewer shuffled S.bob)
          top <- maybe (Spec.assertFailure s "a card atop the viewer's library") pure (Maybe.listToMaybe (Foldable.toList (Map.findWithDefault mempty viewer (GameState.library before))))
          let ownShown = S.runPure S.identityAnswer before (Event.reveal RevealCause.Ordinary viewer top)
              ownShuffled = S.runPure S.identityAnswer ownShown (Event.shuffleLibrary viewer)
              drew = S.runPure S.identityAnswer ownShuffled (Event.drawCard Settle.none viewer)
              shownMemory = Search.remember viewer ownShown (Search.remember viewer before Search.blank)
              shuffledMemory = Search.remember viewer ownShuffled shownMemory
              looseOf remembered =
                Foldable.sum
                  ( do
                      printing <- printingsOf before [top]
                      Foldable.toList (Map.lookup printing (Map.findWithDefault Map.empty viewer (Search.loose remembered)))
                  )
          Spec.assertEqWith s "the viewer's own card, drawn once shuffled atop its library, loosened then taken back" (looseOf shuffledMemory - looseOf shownMemory, looseOf shuffledMemory - looseOf (Search.remember viewer drew shuffledMemory)) (1, 1)

        Spec.it s "each player's memory is brought up to the game before a prompt is answered, from nothing once the log no longer extends what it read" $ do
          (gs, memories) <- recalling s registry
          Spec.assertEqWith s "the log read, for each player" (fmap Search.logged memories) (Map.fromList (fmap (\pid -> (pid, Seq.length (Search.logOf gs))) (Map.keys (GameState.players gs))))
          hiddenCard <- maybe (Spec.assertFailure s "a card in the opponent's library") pure (Maybe.listToMaybe (Search.hidden viewer gs S.bob))
          let stale = Search.blank {Search.remembered = Map.fromList (fmap (\printing -> (hiddenCard, (S.bob, Zone.Library, printing))) (printingsOf gs [hiddenCard])), Search.logged = 1, Search.lastRead = Nothing}
          Spec.assertEqWith s "a memory of a log this game's does not extend, brought up to it, read from nothing" (Search.remember viewer gs stale) (Search.remember viewer gs Search.blank)

        Spec.it s "an opponent's pass in their main phase, a land played and two untapped, weighs worlds dealing them a Grizzly Bears to cast less" $
          fewerBears s registry 10 (\past action -> action == Action.Pass && landPlayed past && Foldable.length (untappedLands past) >= 2) False

        Spec.it s "an opponent's cast in their main phase, a land played, weighs worlds dealing them another Grizzly Bears to cast less, the card cast theirs in every one" $
          fewerBears s registry 11 (\past action -> case action of Action.Cast {} -> landPlayed past; _ -> False) True

        Spec.it s "a restarted priority decision asks its holder again, in the same step, offering the same menu" $ do
          (gs, menu) <- decision s registry
          Spec.assertEqWith s "the step and the menu asked again" (asksAgain (State.runStateT Engine.resumePriority gs)) (Just (TurnRegisters.phase (GameState.turn gs), menu))

        Spec.it s "two playouts of one decision share no state" $ do
          (gs, menu) <- decision s registry
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 400, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
              playout option n = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.rollout (S.fixtureRegistry []) budget Weights.neutral (pure ()) Engine.resumePriority viewer [Search.acting viewer option] gs) (S.seeded n))
          case Search.options viewer gs menu of
            one : two : _ -> do
              first <- playout one 3
              _ <- playout two 3
              again <- playout one 3
              Spec.assertEqWith s "the first option's playout again" again first
            _ -> Spec.assertFailure s "a decision offers two options"

        Spec.it s "a playout is cut off once it begins the turn after its decision's, short of a result" $ do
          (gs, menu) <- decision s registry
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 0, SearchBudget.prompts = 100000, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
          scores <- traverse (\(option, n) -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.rollout (S.fixtureRegistry []) budget Weights.neutral (pure ()) Engine.resumePriority viewer [Search.acting viewer option] gs) (S.seeded n))) (zip (Search.options viewer gs menu) [1 ..])
          Spec.assertBool s (Foldable.all (\score -> abs score < Search.won) scores) ("every playout scored short of a result: " <> show scores)

        Spec.it s "a cut-off playout scores its position by the weights, each side's features weighted" $ do
          (gs, attacker) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareAttackers decider pid candidates | Search.searchable asked decider pid (Search.attacks candidates) -> Just (Asked.game asked, pid)
            _ -> Nothing
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 0, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
              only side feature = Weights.MkWeights {Weights.ours = if side then feature else zero, Weights.theirs = if side then zero else feature}
              scored weights = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.rollout (S.fixtureRegistry []) budget weights (pure ()) Engine.resumeTurnBasedAction attacker [Search.attacking attacker []] gs) (S.seeded 1))
              controlled pid = filter (\oid -> Projection.View.controllerOf oid gs == Just pid) (Set.toList (GameState.battlefield gs))
              creatures pid = filter (\oid -> Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (controlled pid)
              counts pid =
                [ ("life", zero {Features.life = 1}, maybe 0 Player.life (Map.lookup pid (GameState.players gs))),
                  ("hand", zero {Features.hand = 1}, toInteger (Foldable.length (handOf gs pid))),
                  ("power", zero {Features.power = 1}, Foldable.sum (fmap (\oid -> max 0 (Maybe.fromMaybe 0 (Projection.powerOf oid gs))) (creatures pid))),
                  ("toughness", zero {Features.toughness = 1}, Foldable.sum (fmap (\oid -> max 0 (Maybe.fromMaybe 0 (Projection.toughnessOf oid gs))) (creatures pid))),
                  ("lands", zero {Features.lands = 1}, toInteger (Foldable.length (filter (\oid -> Set.member CardType.Land (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (controlled pid)))),
                  ("permanents", zero {Features.permanents = 1}, toInteger (Foldable.length (controlled pid))),
                  ("mana sources", zero {Features.manaSources = 1}, 0)
                ]
          Spec.assertBool s (not (Foldable.null (creatures attacker))) "the attacker controls a creature"
          Foldable.for_ (counts attacker) $ \(name, feature, count) -> do
            got <- scored (only True feature)
            Spec.assertEqWith s ("our " <> name) got count
          Foldable.for_ (foldMap counts (filter (/= attacker) (Map.keys (GameState.players gs)))) $ \(name, feature, count) -> do
            got <- scored (only False feature)
            Spec.assertEqWith s ("their " <> name) got (negate count)

        Spec.it s "CR 605.1 a player's mana sources are the nonland permanents that make them more mana than they cost, turn after turn" $ do
          let counted mine hers = do
                built <- S.buildBoardOrFail s registry (S.board (S.battlefield S.alice mine :| [S.battlefield S.bob hers]) S.alice Phase.PostcombatMain)
                let gs = Staged.state built
                pure (fmap Features.manaSources (Map.elems (Search.featuresOfAll gs)))
              growth host = (S.cardSetup "Wild Growth") {Placement.attached = Just (Label.MkLabel (Text.pack host))}
              forests = ([S.settled "mine" "Forest"], [S.settled "hers" "Forest"])
          taps <- traverse (\name -> counted [S.cardSetup name] []) ["Talisman of Hierarchy", "Azorius Signet", "Llanowar Elves"]
          Spec.assertEqWith s "a Talisman, a Signet and an Elf" taps ([1, 0] <$ taps)
          tapped <- counted [(S.cardSetup "Talisman of Hierarchy") {Placement.tapped = TapState.Tapped}] []
          Spec.assertEqWith s "a tapped Talisman" tapped [1, 0]
          others <- traverse (\name -> counted [S.cardSetup name] []) ["Forest", "City of Brass", "Lotus Petal", "Mana Cylix", "Everflowing Chalice", "Grizzly Bears"]
          Spec.assertEqWith s "two lands, one spent for its mana, one adding what it costs, one adding none and a Bears" others ([0, 0] <$ others)
          growing <- counted (growth "mine" : fst forests) (snd forests)
          Spec.assertEqWith s "Wild Growth on its controller's Forest" growing [1, 0]
          given <- counted (growth "hers" : fst forests) (snd forests)
          Spec.assertEqWith s "Wild Growth on the opponent's Forest" given [0, 1]

        Spec.it s "cut-off playouts evaluated past a win's score are ranked by their positions, each short of a win" $ do
          (gs, attacker) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareAttackers decider pid candidates | Search.searchable asked decider pid (Search.attacks candidates) -> Just (Asked.game asked, pid)
            _ -> Nothing
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 0, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
              living weight = Weights.MkWeights {Weights.ours = zero {Features.life = weight}, Weights.theirs = zero}
              atLife n = gs {GameState.players = Map.adjust (\p -> p {Player.life = n}) attacker (GameState.players gs)}
              scored weights world = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.rollout (S.fixtureRegistry []) budget weights (pure ()) Engine.resumeTurnBasedAction attacker [Search.attacking attacker []] world) (S.seeded 1))
          lower <- scored (living 100) (atLife 20)
          higher <- scored (living 100) (atLife 30)
          Spec.assertEqWith s "life 20 at 100 a point, 1000 tanh 2" lower 964
          Spec.assertEqWith s "life 30 at 100 a point, 1000 tanh 3" higher 995
          vast <- scored (living 1000000) (atLife 20)
          Spec.assertEqWith s "a position a million times a win's score, still short of one" vast (Search.won - 1)
          deficit <- scored (living (-1000000)) (atLife 20)
          Spec.assertEqWith s "a position a million times a loss's score, still short of one" deficit (1 - Search.won)

        Spec.it s "CR 508.1 a restarted declaration of attackers asks its declarer again, offering the same creatures" $ do
          (gs, offered) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareAttackers decider pid candidates | Search.searchable asked decider pid (Search.attacks candidates) -> Just (Asked.game asked, (pid, candidates))
            _ -> Nothing
          Spec.assertEqWith s "the declarer and the creatures asked again" (declaresAgain (State.runStateT Engine.resumeTurnBasedAction gs)) (Just (Left offered))

        Spec.it s "CR 509.1 a restarted declaration of blockers asks its declarer again, offering the same creatures" $ do
          (gs, offered) <- capturing s registry 3 "a declaration of blockers" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareBlockers decider pid blockers attackers | Search.firstBlocks pid (Asked.game asked) && Search.searchable asked decider pid (Search.blocks blockers) -> Just (Asked.game asked, (pid, blockers, attackers))
            _ -> Nothing
          Spec.assertEqWith s "the declarer and the creatures asked again" (declaresAgain (State.runStateT Engine.resumeTurnBasedAction gs)) (Just (Right offered))

        Spec.it s "CR 805.10b / 805.10d a searched declaration answers the part its declarer decides, not a part handed to another player" $ do
          let (mine, handed, attacker) = (ObjectId.MkObjectId 1, ObjectId.MkObjectId 2, ObjectId.MkObjectId 3)
              blocked = Map.singleton mine (Set.singleton attacker)
              fits :: Search.Pick -> Prompt.Prompt r -> Bool
              fits (Search.MkPick pick) prompt = case pick prompt of
                Search.Fits _ -> True
                _ -> False
          Spec.assertBool s (not (fits (Search.blocking S.dave blocked) (Prompt.DeclareBlockers (Decider.MkDecider S.bob) S.dave [(handed, [attacker])] [attacker]))) "the part bob decides waits"
          Spec.assertBool s (fits (Search.blocking S.dave blocked) (Prompt.DeclareBlockers (Decider.MkDecider S.dave) S.dave [(mine, [attacker])] [attacker])) "dave's own part fits"
          Spec.assertBool s (not (fits (Search.attacking S.dave [mine]) (Prompt.DeclareAttackers (Decider.MkDecider S.bob) S.dave [handed]))) "the attack part bob decides waits"
          Spec.assertBool s (fits (Search.attacking S.dave [mine]) (Prompt.DeclareAttackers (Decider.MkDecider S.dave) S.dave [mine])) "dave's own attack part fits"

        Spec.it s "the search bot attacks an opponent at 1 life who has nothing untapped" $ do
          (_, asked) <- openAttack s registry
          declared <- traverse (searched s asked) [1 .. 4]
          Spec.assertBool s (not (Foldable.any Foldable.null declared)) "attacked in every seed"

        Spec.it s "the search bot at 3 life keeps its only creature home before a tapped Hill Giant that would kill it on the swing back" $ do
          asked <- swingBack s registry
          declared <- traverse (searchedAt s (fst PlayOptions.bot) Weights.neutral asked) [1 .. 8]
          Spec.assertEqWith s "no attack in any seed" declared ([] <$ declared)

        Spec.it s "the search bot waits on its breathe at the prompts its playouts answer, flat or by an information-set tree" $ do
          (_, asked) <- openAttack s registry
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              breaths method = State.execStateT (Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (Registry.hoist Trans.lift (S.fixtureRegistry [])) (budget method) Weights.neutral Search.known (pure []) (pure Search.blank) Search.unkept (Game.underneath (State.modify' (+ 1))) Search.unhurried) asked) (S.seeded 1))) (0 :: Natural.Type.Natural)
          flatly <- breaths SearchMethod.Flat
          treed <- breaths SearchMethod.InformationSet
          -- Two samples of at least two choices: more breaths than playouts.
          Spec.assertBool s (flatly > 4 && treed > 4) ("breathed " <> show (flatly, treed))

        Spec.it s "the search bot whose clock runs out stops playing out there, taking the best option played out so far against an opponent at 1 life who has nothing untapped, flat or by an information-set tree" $ do
          (_, asked) <- openAttack s registry
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 4, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              -- A clock counting the times it is asked, out from the `after`th.
              counting after = pure (Game.underneath (State.state (\asks -> (asks >= after, asks + 1))))
              timed method after seed = State.runStateT (Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (Registry.hoist Trans.lift (S.fixtureRegistry [])) (budget method) Weights.neutral Search.known (pure []) (pure Search.blank) Search.unkept (pure ()) (counting after)) asked) (S.seeded seed))) (0 :: Natural.Type.Natural)
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            unlimited <- timed method 1000 1
            Spec.assertBool s (snd unlimited > 4) ("asked before each playout but the first, unlimited: " <> show (snd unlimited))
            runs <- traverse (timed method 1) [1 .. 4]
            Spec.assertEqWith s "asked twice, out the second time: two playouts" (fmap snd runs) (2 <$ runs)
            Spec.assertBool s (Foldable.all (either (const False) (not . Foldable.null) . fst) runs) ("attacked in every seed: " <> show (fmap fst runs))
            cut <- traverse (timed method 0) [1 .. 4]
            Spec.assertEqWith s "asked once, out the first time: one playout, of declaring no attack" cut ((Right [], 1) <$ cut)

        Spec.it s "the search bot whose clock ran out after one playout, of declaring no attack, takes it even at a mistaken decision, flat or by an information-set tree" $ do
          (_, asked) <- openAttack s registry
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 4, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 100, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              timed method seed = Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) (budget method) Weights.neutral Search.known (pure []) (pure Search.blank) Search.unkept (pure ()) (pure (pure True))) asked) (S.seeded seed))
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            declared <- traverse (timed method) [1 .. 4]
            Spec.assertEqWith s "no attack in every seed" declared (Right [] <$ declared)

        Spec.it s "the information-set search bot declines an attack into an untapped blocker and open mana a pump spell in hand may punish, which the flat one makes" $ do
          asked <- intoOpenMana s registry
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 48, SearchBudget.turns = 0, SearchBudget.prompts = 80, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              weights = Weights.neutral {Weights.theirs = (Weights.theirs Weights.neutral) {Features.life = 4}}
          -- One seed each: the case's cost is its playouts, and seeds 1 to 16
          -- all split this way at this budget, as 32 samples or 30 prompts
          -- do not.
          flatly <- searchedAt s (budget SearchMethod.Flat) weights asked 1
          Spec.assertBool s (not (Foldable.null flatly)) "the flat bot attacked"
          treed <- searchedAt s (budget SearchMethod.InformationSet) weights asked 1
          Spec.assertEqWith s "the information-set bot's attackers" treed []

        Spec.it s "CR 601.2c the search bot casting Shock with an opponent at 2 life aims it at them, flat or by an information-set tree" $ do
          gs <- shockAtTwo s registry 1
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          flatly <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "Shock at Bob in every seed, flat" flatly (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ flatly)
          treed <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "Shock at Bob in every seed, by the tree" treed (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ treed)

        Spec.it s "CR 603.3d the search bot casting Shock beside Rockslide Sorcerer with an opponent at 3 life aims both Shock and the Sorcerer's trigger at them, flat or by an information-set tree" $ do
          gs <- shockBesideSorcerer s registry
          -- Prompts enough for the lethal line to resolve and too few for any
          -- other to win: one sample tells them apart.
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 20, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              expected = Just [Set.singleton (Recipient.ToPlayer S.bob), Set.singleton (Recipient.ToPlayer S.bob)]
              aimedAt line = do
                Search.Targeted targets <- line
                pure (Set.unions (Map.elems targets))
          flatly <- traverse (fmap (fmap aimedAt) . linedIn s 2 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "Shock, then the trigger, at Bob in every seed, flat" flatly (expected <$ flatly)
          treed <- traverse (fmap (fmap aimedAt) . linedIn s 2 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "Shock, then the trigger, at Bob in every seed, by the tree" treed (expected <$ treed)

        Spec.it s "CR 601.2b the search bot casting Abrade chooses its damage mode and aims it at the Grizzly Bears rather than destroy the Ornithopter, flat or by an information-set tree" $ do
          (gs, bears) <- abradeAtBears s registry
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 4, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              expected = Just ([Seq.singleton (ModeIndex.MkModeIndex 0)], [] :: [Natural.Type.Natural], Set.singleton (Recipient.ToCreature bears))
          flatly <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "Abrade's damage at the Bears in every seed, flat" flatly (expected <$ flatly)
          treed <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "Abrade's damage at the Bears in every seed, by the tree" treed (expected <$ treed)

        Spec.it s "CR 601.2c the search bot casting Forked Bolt with an opponent at 2 life announces one target and aims it at them, flat or by an information-set tree" $ do
          gs <- forkedBoltAtTwo s registry
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              expected = Just ([], [1 :: Natural.Type.Natural], Set.singleton (Recipient.ToPlayer S.bob))
          flatly <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "one target, Bob, in every seed, flat" flatly (expected <$ flatly)
          treed <- traverse (fmap (fmap answersOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "one target, Bob, in every seed, by the tree" treed (expected <$ treed)

        Spec.it s "CR 601.2b the search bot casting Fireblast with both its costs payable and an opponent at 4 life aims it at them past its choice of cost, flat or by an information-set tree" $ do
          gs <- castingAtLife s registry ["Fireblast"] (replicate 6 "Mountain") ["Grizzly Bears"] 4
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              expected = Just (True, Set.singleton (Recipient.ToPlayer S.bob))
              costed line =
                ( not
                    ( Foldable.null
                        ( do
                            Search.Costed _ <- line
                            pure ()
                        )
                    ),
                  recipientsOf line
                )
          flatly <- traverse (fmap (fmap costed) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "a cost chosen, then Bob, in every seed, flat" flatly (expected <$ flatly)
          treed <- traverse (fmap (fmap costed) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "a cost chosen, then Bob, in every seed, by the tree" treed (expected <$ treed)

        Spec.it s "CR 601.2b the search bot casting Burst Lightning with five Mountains and an opponent at 4 life kicks it and aims it at them, flat or by an information-set tree" $ do
          gs <- castingAtLife s registry ["Burst Lightning"] (replicate 5 "Mountain") ["Grizzly Bears"] 4
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              expected = Just ([1 :: Natural.Type.Natural], Set.singleton (Recipient.ToPlayer S.bob))
              kicked line =
                ( do
                    Search.Kicked _ _ (KickerDecision.Pays times) <- line
                    pure times,
                  recipientsOf line
                )
          flatly <- traverse (fmap (fmap kicked) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "kicked once, at Bob, in every seed, flat" flatly (expected <$ flatly)
          treed <- traverse (fmap (fmap kicked) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "kicked once, at Bob, in every seed, by the tree" treed (expected <$ treed)

        Spec.it s "CR 702.47a the search bot casting Glacial Ray with four Mountains, another Glacial Ray in hand and an opponent at 4 life splices the other onto it and aims both at them, flat or by an information-set tree" $ do
          gs <- castingAtLife s registry ["Glacial Ray", "Glacial Ray"] (replicate 4 "Mountain") [] 4
          -- Prompts enough for the lethal line to resolve and too few for any
          -- other to win: one sample tells them apart.
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 20, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              expected = Just ([1 :: Int], Set.singleton (Recipient.ToPlayer S.bob))
              spliced line =
                ( do
                    Search.Spliced cards <- line
                    pure (Foldable.length cards),
                  recipientsOf line
                )
          flatly <- traverse (fmap (fmap spliced) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "one card spliced, at Bob, in every seed, flat" flatly (expected <$ flatly)
          treed <- traverse (fmap (fmap spliced) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "one card spliced, at Bob, in every seed, by the tree" treed (expected <$ treed)

        Spec.it s "CR 702.42a the search bot casting Dream's Grip with two Islands searches it entwined and not" $ do
          steps <- castLines s =<< castingAtLife s registry ["Dream's Grip"] (replicate 2 "Island") ["Grizzly Bears"] 20
          Spec.assertEqWith
            s
            "both answers searched"
            ( Set.fromList
                ( do
                    Search.Entwined entwined <- steps
                    pure entwined
                )
            )
            (Set.fromList [EntwineDecision.Declines, EntwineDecision.Entwines])

        Spec.it s "CR 702.27a the search bot casting Elvish Fury with five Forests searches it bought back and not" $ do
          steps <- castLines s =<< castingAtLife s registry ["Elvish Fury"] (replicate 5 "Forest") ["Grizzly Bears"] 20
          Spec.assertEqWith
            s
            "both answers searched"
            ( Set.fromList
                ( do
                    Search.BoughtBack bought <- steps
                    pure bought
                )
            )
            (Set.fromList [BuybackDecision.Declines, BuybackDecision.BuysBack])

        Spec.it s "CR 702.132a the search bot casting Magma Hellion with seven Mountains searches it asking the opponent to assist and not" $ do
          steps <- castLines s =<< castingAtLife s registry ["Magma Hellion"] (replicate 7 "Mountain") ["Grizzly Bears"] 20
          Spec.assertEqWith
            s
            "both answers searched"
            ( Set.fromList
                ( do
                    Search.Assisted assistant <- steps
                    pure assistant
                )
            )
            (Set.fromList [Nothing, Just S.bob])

        Spec.it s "CR 107.3a the search bot casting Blaze with four Mountains and an opponent at 3 life announces X = 3 and aims it at them, flat or by an information-set tree" $ do
          gs <- castingAtLife s registry ["Blaze"] (replicate 4 "Mountain") ["Grizzly Bears"] 3
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              expected = Just ([3 :: Natural.Type.Natural], Set.singleton (Recipient.ToPlayer S.bob))
              valued line =
                ( do
                    Search.Valued _ value <- line
                    pure value,
                  recipientsOf line
                )
          flatly <- traverse (fmap (fmap valued) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "X = 3, at Bob, in every seed, flat" flatly (expected <$ flatly)
          treed <- traverse (fmap (fmap valued) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "X = 3, at Bob, in every seed, by the tree" treed (expected <$ treed)

        Spec.it s "CR 601.2c the search bot casting Shock with an opponent at 2 life beside sixteen Grizzly Bears aims it at them, past the lines it searches at its priority decision, flat or by an information-set tree" $ do
          gs <- shockAtTwo s registry 16
          -- Prompts enough for the lethal line to resolve and too few for any
          -- other to win: one sample tells them apart.
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 16, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          steps <- castLines s gs
          Spec.assertBool s (Foldable.null steps) "no line searched at the priority decision"
          flatly <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "Shock at Bob in every seed, flat" flatly (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ flatly)
          treed <- traverse (fmap (fmap recipientsOf) . linedIn s 1 (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "Shock at Bob in every seed, by the tree" treed (Just (Set.singleton (Recipient.ToPlayer S.bob)) <$ treed)

        Spec.it s "CR 601.2c the search bot casting Boulderfall beside ten Grizzly Bears plays out each single target and none of the sets of three" $ do
          -- Whether the choice of that many targets is played out: `breathe`
          -- fails at the first prompt a playout answers.
          gs <- castingAtLife s registry ["Boulderfall"] (replicate 8 "Mountain") (replicate 10 "Grizzly Bears") 20
          let playedOut count = do
                (action, steps, asked) <- maybe (Spec.assertFailure s "no choice of targets") pure (targetsAsked count gs)
                let held = Search.MkAiming {Search.decisionGame = gs, Search.decisionAction = action, Search.stepsAnswered = steps, Search.stepsAhead = []}
                    searcher = Search.search (S.fixtureRegistry []) PlayOptions.budget Weights.neutral Search.known (pure []) (pure Search.blank) (Search.MkAim (pure Search.nothingKept {Search.aiming = Just held}) (const (pure ()))) (Trans.lift (Except.throwE (Text.pack "a playout"))) Search.unhurried
                answered <- Except.runExceptT (State.evalStateT (Answerer.unwrap searcher asked) (S.seeded 1))
                pure (fmap (fmap Set.size . Map.elems) answered)
          three <- playedOut 3
          Spec.assertEqWith s "three targets taken with no playout" three (Right [3])
          one <- playedOut 1
          Spec.assertEqWith s "one target played out" one (Left (Text.pack "a playout"))

        Spec.it s "CR 601.2g the search bot with a Plains, an Island and a Forest casts Volunteer Militia tapping the Plains alone, and taps nothing for mana at priority, flat or by an information-set tree" $ do
          gs <- militiaOnThreeLands s registry
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          flatly <- traverse (alicesTurn s "Volunteer Militia" (budget SearchMethod.Flat) gs) [1 .. 4]
          Spec.assertEqWith s "the Militia cast, one land tapped at most, in every seed, flat" flatly (Just (True, 1) <$ flatly)
          treed <- traverse (alicesTurn s "Volunteer Militia" (budget SearchMethod.InformationSet) gs) [1 .. 4]
          Spec.assertEqWith s "the Militia cast, one land tapped at most, in every seed, by the tree" treed (Just (True, 1) <$ treed)

        Spec.it s "CR 117.3d the search bot passes in its end step rather than activate Drudge Skeletons' regeneration for nothing, flat or by an information-set tree" $ do
          asked <- atEndWith s registry ["Swamp", "Drudge Skeletons"]
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 0, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            taken <- traverse (searchedAt s (budget method) Weights.neutral asked) [1 .. 8]
            Spec.assertEqWith s ("a pass in every seed, " <> show method) taken (Action.Pass <$ taken)

        Spec.it s "CR 118.5 a playout activates Hopping Automaton's {0} ability, or Crypt Rats' {X} with no Swamp, at most once a turn"
          . Foldable.for_ ["Hopping Automaton", "Crypt Rats"]
          $ \name -> do
            asked <- atEndWith s registry [name]
            Foldable.for_ [Playout.Greedy, Playout.Tactical] $ \playout -> do
              counts <- traverse (activationsIn s playout (Asked.game asked)) [1 .. 16]
              Spec.assertEqWith s (name <> " activated once at most, and once in some seed, " <> show playout) (Foldable.maximum (0 : counts)) 1

        Spec.it s "CR 107.3a the search bot with two Swamps, having activated Crypt Rats for X = 0, searches it again for X = 1 and 2 alone, and not at all with no Swamp" $ do
          let valued asked action = Set.fromList $ do
                (_, line) <- Search.aimed S.alice (Asked.game asked) action
                Search.Valued _ value <- foldMap NonEmpty.toList line
                pure value
              offered asked = case Asked.prompt asked of
                Prompt.ChooseAction _ pid menu -> (filter isActivation menu, filter isActivation (Search.options pid (Asked.game asked) menu))
                _ -> ([], [])
          rich <- atEndWith s registry ["Swamp", "Swamp", "Crypt Rats"]
          Spec.assertEqWith s "0, 1 and 2 at first" (fmap (valued rich) (snd (offered rich))) [Set.fromList [0, 1, 2]]
          richAgain <- activatedForNothing s rich
          Spec.assertEqWith s "1 and 2 the second time" (fmap (valued richAgain) (snd (offered richAgain))) [Set.fromList [1, 2]]
          poor <- atEndWith s registry ["Crypt Rats"]
          Spec.assertEqWith s "with no Swamp, searched at first" (Foldable.length (snd (offered poor))) 1
          poorAgain <- activatedForNothing s poor
          let (legal, sought) = offered poorAgain
          Spec.assertEqWith s "then offered by the rules" (Foldable.length legal) 1
          Spec.assertEqWith s "and not searched" sought []

        Spec.it s "CR 514.2 the search bot passes in its end step rather than tap its creatures to pump Llanowar Behemoth until end of turn, a playout cut off within the turn, flat or by an information-set tree" $ do
          asked <- atEndWith s registry ["Llanowar Behemoth", "Grizzly Bears"]
          let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 0, SearchBudget.prompts = 10, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            taken <- traverse (searchedAt s (budget method) Weights.neutral asked) [1 .. 8]
            Spec.assertEqWith s ("a pass in every seed, " <> show method) taken (Action.Pass <$ taken)

        Spec.it s "CR 514.2 the search bot with two Mountains passes in Bob's draw step rather than pump Weaselback Redcap until end of turn, flat or by an information-set tree" $ do
          asked <- besideAttackers s registry "Weaselback Redcap" ["Mountain", "Mountain"] ["Grizzly Bears", "Grizzly Bears"]
          case Asked.prompt asked of
            Prompt.ChooseAction _ _ menu -> Spec.assertEqWith s "the pump offered by the rules" (Foldable.length (filter isActivation menu)) 1
            _ -> Spec.assertFailure s "no priority decision"
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            taken <- traverse (searchedAt s PlayOptions.budget {SearchBudget.method = method} Weights.neutral asked) [1 .. 8]
            Spec.assertEqWith s ("a pass in every seed, " <> show method) taken (Action.Pass <$ taken)

        Spec.it s "the search bot keeps Moment of Triumph rather than cast it for 2 life alone, and casts it on its Grizzly Bears blocking a Hill Giant, flat or by an information-set tree" $ do
          let bears = ["Grizzly Bears"]
              main hers = pumping s registry "Moment of Triumph" S.alice S.precombatMain hers bears (\_ _ gs -> gs)
          resting <- main bears
          alone <- main []
          blocking <- pumping s registry "Moment of Triumph" S.bob (Phase.Combat CombatStep.DeclareBlockers) bears ["Hill Giant"] (flip (fighting S.alice))
          Foldable.for_ ((,) <$> [SearchMethod.Flat, SearchMethod.InformationSet] <*> [2, 8]) $ \(method, samples) -> do
            let deciding asked = traverse (searchedAt s PlayOptions.budget {SearchBudget.method = method, SearchBudget.samples = samples} Weights.neutral asked) [1 .. 8]
            kept <- traverse deciding [alone, resting]
            Spec.assertEqWith s ("a pass in every seed, without a creature and with, " <> show (method, samples)) kept (fmap (Action.Pass <$) kept)
            used <- deciding blocking
            Spec.assertBool s (Foldable.all isCast used) ("cast in every seed, " <> show (method, samples))

        Spec.it s "a pump spell squanders its card where it helps no creature of its caster's" $ do
          let moment = "Moment of Triumph"
              combat = Phase.Combat
              still _ _ gs = gs
              attacking = fighting S.bob
              attacked mine his = fighting S.alice his mine
              unblocked life _ his = withLife life . fighting S.alice his []
              again gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.remaining = Seq.singleton (combat CombatStep.CombatDamage)}}
              -- What is cast in which phase, how the board stands, and
              -- whether the card is squandered whatever the target, on
              -- Alice's Grizzly Bears and on Bob's.
              table =
                [ ("no creature fighting", moment, S.precombatMain, still, (True, True, True)),
                  ("at 5 life, nothing coming", moment, S.precombatMain, \_ _ -> withLife 5, (True, True, True)),
                  ("hers attacking", moment, combat CombatStep.DeclareAttackers, \mine _ -> attacking mine [], (False, False, True)),
                  ("hers blocking", moment, combat CombatStep.DeclareBlockers, attacked, (False, False, True)),
                  ("CR 510.3 damage dealt", moment, combat CombatStep.CombatDamage, attacked, (True, True, True)),
                  ("CR 510.4 a second damage step to come", moment, combat CombatStep.CombatDamage, \mine his -> again . attacked mine his, (False, False, True)),
                  ("his attacking her, 6 life left", moment, combat CombatStep.DeclareAttackers, unblocked 8, (True, True, True)),
                  ("his attacking her, 5 life left", moment, combat CombatStep.DeclareAttackers, unblocked 7, (False, False, False)),
                  ("Giant Growth, his attacking her, 5 life left", "Giant Growth", combat CombatStep.DeclareAttackers, unblocked 7, (True, True, True)),
                  ("Giant Growth, no creature fighting", "Giant Growth", S.precombatMain, still, (True, True, True)),
                  ("CR 307.1 Monstrous Growth, a sorcery", "Monstrous Growth", S.precombatMain, still, (False, False, True)),
                  ("CR 307.1 Monstrous Growth after combat", "Monstrous Growth", Phase.PostcombatMain, still, (True, True, True)),
                  ("CR 702.85a Violent Outburst, which cascades", "Violent Outburst", S.precombatMain, still, (False, False, False)),
                  ("CR 702.27a Elvish Fury, which may be bought back", "Elvish Fury", S.precombatMain, still, (False, False, False)),
                  ("CR 603.2 Lumaret's Favor, which triggers when cast", "Lumaret's Favor", S.precombatMain, still, (False, False, False)),
                  ("CR 702.34a Giant Growth from a graveyard", "Giant Growth", S.precombatMain, \_ _ gs -> gs {GameState.objects = fmap (\object -> if Object.zone object == Zone.Hand then object {Object.zone = Zone.Graveyard} else object) (GameState.objects gs)}, (False, False, False)),
                  ("CR 601.3 Warrior's Stand, castable only when attacked", "Warrior's Stand", S.precombatMain, still, (False, False, False)),
                  ("CR 716.3d Shield's Might, Garenbrig Carver to cast later", "Garenbrig Carver", S.precombatMain, still, (False, False, False)),
                  ("Glorious Charge, no creature fighting", "Glorious Charge", S.precombatMain, still, (True, True, True)),
                  ("Glorious Charge, hers attacking", "Glorious Charge", combat CombatStep.DeclareAttackers, \mine _ -> attacking mine [], (False, False, False)),
                  ("Shock, no pump", "Shock", S.precombatMain, still, (False, False, False))
                ]
          Foldable.for_ table $ \(what, name, phase, change, expected) -> do
            gs <- fmap Asked.game (pumping s registry name S.alice phase ["Grizzly Bears"] ["Grizzly Bears"] change)
            let at pid = [Search.Targeted (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (Set.fromList (fmap Recipient.ToCreature (creaturesOf pid gs))))]
                judged steps = fmap (\action -> Search.squanders S.alice gs action steps) (castsInHand gs)
            Spec.assertEqWith s what (judged [], judged (at S.alice), judged (at S.bob)) (let (whatever, hers, his) = expected in ([whatever], [hers], [his]))
            Spec.assertEqWith s (what <> ", searched whatever the target") (Search.options S.alice gs (castsInHand gs)) (let (whatever, _, _) = expected in if whatever then [] else castsInHand gs)

        Spec.it s "CR 601.2c Tandem Tactics squanders its card aimed at nothing" $ do
          gs <- fmap Asked.game (pumping s registry "Tandem Tactics" S.alice (Phase.Combat CombatStep.DeclareAttackers) ["Grizzly Bears"] [] (\mine _ -> fighting S.bob mine []))
          let announced = do
                (_, line) <- foldMap (Search.aimed S.alice gs) (castsInHand gs)
                Search.Announced counts <- foldMap NonEmpty.toList line
                pure (Foldable.sum counts)
          Spec.assertEqWith s "the numbers of targets of the lines searched" announced [1]

        Spec.it s "CR 601.2c a pump spell's targets searched past its announcement are its caster's creatures it would help" $ do
          gs <- fmap Asked.game (pumping s registry "Moment of Triumph" S.alice (Phase.Combat CombatStep.DeclareAttackers) ["Grizzly Bears"] ["Grizzly Bears"] (\mine _ -> fighting S.bob mine []))
          let lines' = foldMap (\action -> Search.onward S.alice (Search.MkAiming gs action [] []) gs) (castsInHand gs)
          Spec.assertEqWith s "the lines left" lines' [pure (Search.Targeted (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (Set.fromList (fmap Recipient.ToCreature (creaturesOf S.alice gs)))))]

        Spec.it s "CR 117.1a a pump spell answers what may harm its caster's creature or kill its caster" $ do
          let atBears mine = Just (Recipient.ToCreature <$> mine)
              atHer _ = Just [Recipient.ToPlayer S.alice]
              table :: [(String, String, [ObjectId.ObjectId] -> Maybe [Recipient.Recipient], Integer, Bool)]
              table =
                [ ("Shock at her Bears", "Shock", atBears, 20, False),
                  ("Shock at her, 6 life left", "Shock", atHer, 8, True),
                  ("Shock at her, 5 life left", "Shock", atHer, 7, False),
                  ("CR 107.3 Blaze at her, for an X", "Blaze", atHer, 20, False),
                  ("Pyroclasm", "Pyroclasm", const Nothing, 20, False),
                  ("Divination", "Divination", const Nothing, 20, True),
                  ("Hill Giant", "Hill Giant", const Nothing, 20, True)
                ]
          Foldable.for_ table $ \(what, name, target, life, expected) -> do
            printing <- S.printingOf s registry name
            gs <- fmap Asked.game . pumping s registry "Moment of Triumph" S.alice S.precombatMain ["Grizzly Bears"] [] $ \mine _ gs ->
              let (oid, stacked) = S.spellOnStack printing S.bob gs
                  bound = Binding.fromChoices (foldMap (Map.singleton (SlotName.MkSlotName (Text.pack "target")) . Set.fromList) (target mine)) Nothing (Seq.singleton (ModeIndex.MkModeIndex 0))
               in withLife life stacked {GameState.objects = Map.adjust (\object -> object {Object.bindings = bound}) oid (GameState.objects stacked)}
            Spec.assertEqWith s what (fmap (\action -> Search.squanders S.alice gs action []) (castsInHand gs)) [expected]

        Spec.it s "a pump is premature while what it pumps neither attacks nor blocks, unless waiting would lose it something" $ do
          let judged name others change = do
                asked <- besideAttackers s registry name others ["Grizzly Bears"]
                let gs = Asked.game asked
                    his = filter (\oid -> Projection.View.controllerOf oid gs == Just S.bob) (Set.toList (GameState.battlefield gs))
                pure $ case Asked.prompt asked of
                  Prompt.ChooseAction _ pid menu -> do
                    action@(Action.Activate mine _) <- menu
                    attacker <- his
                    pure (Search.premature pid (change mine attacker gs) action)
                  _ -> []
              still _ _ gs = gs
              turned f gs = gs {GameState.turn = f (GameState.turn gs)}
              fought attacker blockers = turned (\turn -> turn {TurnRegisters.combat = (TurnRegisters.combat turn) {Combat.attackers = Map.singleton attacker (AttackTarget.OfPlayer S.bob), Combat.blockers = Map.singleton attacker (Set.fromList blockers)}})
              red = Mana.MkMana [ManaUnit.plain (ManaType.Colored Color.Red)]
              two = replicate 2 "Mountain"
              table =
                [ ("Weaselback Redcap at rest", "Weaselback Redcap", two, still, True),
                  ("the Redcap attacking", "Weaselback Redcap", two, \mine _ -> fought mine [], False),
                  ("the Redcap blocking", "Weaselback Redcap", two, \mine his -> fought his [mine], False),
                  ("the Redcap beside another's attack", "Weaselback Redcap", two, \_ his -> fought his [], True),
                  ("CR 405.1 an object on the stack", "Weaselback Redcap", two, \_ his -> turned (\turn -> turn {TurnRegisters.stack = [his]}), False),
                  ("CR 500.5 mana in the pool", "Weaselback Redcap", two, \_ _ gs -> gs {GameState.manaPool = Map.singleton S.alice red}, False),
                  ("CR 500.5 mana in Bob's pool", "Weaselback Redcap", two, \_ _ gs -> gs {GameState.manaPool = Map.singleton S.bob red}, True),
                  ("Leonin Sun Standard, no creature fighting", "Leonin Sun Standard", ["Plains", "Plains"], still, True),
                  ("the Standard, a creature attacking", "Leonin Sun Standard", ["Plains", "Plains"], \_ his -> fought his [], False),
                  ("CR 602.5b Kraven's Cats, once each turn", "Kraven's Cats", replicate 3 "Forest", still, True),
                  ("CR 602.5b Atarka Beastbreaker, only at 8 total power", "Atarka Beastbreaker", "Craw Wurm" : replicate 5 "Forest", still, False),
                  ("Llanowar Behemoth, a creature tapped", "Llanowar Behemoth", [], still, False),
                  ("Flowstone Shambler, a toughness lowered", "Flowstone Shambler", two, still, False),
                  ("CR 701.19a Drudge Skeletons, no pump", "Drudge Skeletons", ["Swamp"], still, False)
                ]
          Foldable.for_ table $ \(what, name, others, change, expected) -> do
            found <- judged name others change
            Spec.assertEqWith s what found [expected]

        Spec.it s "the search bot in its own upkeep or draw step passes rather than put Tiger Claws on its Horned Troll or regenerate it, and has the Claws on the battlefield by the end of the turn, flat or by an information-set tree" $ do
          let budget method = PlayOptions.budget {SearchBudget.method = method}
          Foldable.for_ [BeginningStep.Upkeep, BeginningStep.DrawStep] $ \step -> do
            asked <- beginning s registry step ["Tiger Claws"] ("Horned Troll" : replicate 3 "Forest")
            case Asked.prompt asked of
              Prompt.ChooseAction _ _ menu -> Spec.assertEqWith s "the Claws and the regeneration offered by the rules" (Foldable.length (filter isCast menu), Foldable.length (filter isActivation menu)) (1, 1)
              _ -> Spec.assertFailure s "no priority decision"
            Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
              taken <- traverse (searchedAt s (budget method) Weights.neutral asked) [1 .. 8]
              Spec.assertEqWith s ("a pass in every seed, " <> show (step, method)) taken (Action.Pass <$ taken)
              Monad.when (step == BeginningStep.Upkeep) $ do
                played <- traverse (alicesTurn s "Tiger Claws" (budget method) (Asked.game asked)) [1, 2]
                Spec.assertEqWith s ("the Claws on the battlefield, three lands tapped, in every seed, " <> show method) played (Just (True, 3) <$ played)

        Spec.it s "an action in its player's own upkeep or draw step is premature where their main phase would offer it, unless waiting would lose it something" $ do
          let judged step hand permanents change = do
                asked <- beginning s registry step hand permanents
                pure $ case Asked.prompt asked of
                  Prompt.ChooseAction _ pid menu -> fmap (Search.premature pid (change (Asked.game asked))) (filter (\action -> isCast action || isActivation action) menu)
                  _ -> []
              turned f gs = gs {GameState.turn = f (GameState.turn gs)}
              green = Mana.MkMana [ManaUnit.plain (ManaType.Colored Color.Green)]
              upkeep = BeginningStep.Upkeep
              draw = BeginningStep.DrawStep
              table =
                [ ("Shock in the upkeep", upkeep, ["Shock"], ["Mountain"], id, True),
                  ("Shock in the draw step", draw, ["Shock"], ["Mountain"], id, True),
                  ("Shock in Bob's upkeep", upkeep, ["Shock"], ["Mountain"], turned (\turn -> turn {TurnRegisters.activePlayer = S.bob}), False),
                  ("Shock in the main phase", upkeep, ["Shock"], ["Mountain"], turned (\turn -> turn {TurnRegisters.phase = Phase.PrecombatMain}), False),
                  ("CR 405.1 Shock, an object on the stack", upkeep, ["Shock"], ["Mountain"], \gs -> turned (\turn -> turn {TurnRegisters.stack = take 1 (Set.toList (GameState.battlefield gs))}) gs, False),
                  ("CR 500.5 Shock, mana in the pool", upkeep, ["Shock"], ["Mountain"], \gs -> gs {GameState.manaPool = Map.singleton S.alice green}, False),
                  ("CR 104.3c Shock in the upkeep, no card to draw", upkeep, ["Shock"], ["Mountain"], \gs -> gs {GameState.library = Map.insert S.alice Seq.empty (GameState.library gs)}, False),
                  ("Shock in the draw step, no card left", draw, ["Shock"], ["Mountain"], \gs -> gs {GameState.library = Map.insert S.alice Seq.empty (GameState.library gs)}, True),
                  ("CR 701.19a Horned Troll", upkeep, [], ["Horned Troll", "Forest"], id, True),
                  ("CR 701.23a Worldly Tutor before the draw", upkeep, ["Worldly Tutor"], ["Forest"], id, False),
                  ("Worldly Tutor after it", draw, ["Worldly Tutor"], ["Forest"], id, True),
                  ("CR 701.22a Crystal Ball before the draw", upkeep, [], ["Crystal Ball", "Forest"], id, False),
                  ("CR 602.5b Augur il-Vec, only in the upkeep", upkeep, [], ["Augur il-Vec"], id, False)
                ]
          Foldable.for_ table $ \(what, step, hand, permanents, change, expected) -> do
            found <- judged step hand permanents change
            Spec.assertEqWith s what found [expected]

        Spec.it s "CR 117.3d the search bot holding Counterspell passes rather than counter its own Boomerang aimed at Bob's Grizzly Bears, making a mistake at no decision or at every one, flat or by an information-set tree" $ do
          asked <- ownSpellOnStack s registry
          Foldable.for_
            ( do
                m <- [0, 100]
                method <- [SearchMethod.Flat, SearchMethod.InformationSet]
                pure (m, method)
            )
            $ \(mistakes, method) -> do
              let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 0, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Polar, SearchBudget.mistakes = mistakes, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
              taken <- traverse (searchedAt s budget Weights.neutral asked) [1 .. 8]
              Spec.assertEqWith s ("a pass in every seed, " <> show (mistakes, method)) taken (Action.Pass <$ taken)

        Spec.it s "CR 117.3d the search bot passes in its first main phase rather than pump Flowstone Shambler, a lucky playout short of the margin, flat or by an information-set tree" $ do
          asked <- flowstoneShambler s registry
          taken <- traverse (searchedAt s (convinced SearchMethod.Flat) Weights.neutral asked) [1 .. 8]
          Spec.assertEqWith s "a pass in every seed, at parun play's budget" taken (Action.Pass <$ taken)
          -- Playouts whose combat is random, so that luck alone favours the pump.
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            lucky <- traverse (searchedAt s (convinced method) {SearchBudget.playout = Playout.Polar, SearchBudget.finals = 0, SearchBudget.samples = 6, SearchBudget.margin = 2} Weights.neutral asked) [1 .. 8]
            Spec.assertEqWith s ("a pass in every seed, combat random, " <> show method) lucky (Action.Pass <$ lucky)

        Spec.it s "the search bot with two lands and no other spell casts Talisman of Hierarchy, not Lotus Petal, in its last main phase, flat or by an information-set tree" $ do
          let budget method = PlayOptions.budget {SearchBudget.method = method}
          rock <- holdingAfterCombat s registry "Talisman of Hierarchy" "Plains"
          petal <- holdingAfterCombat s registry "Lotus Petal" "Plains"
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            taken <- traverse (searchedAt s (budget method) Weights.neutral rock) [1 .. 8]
            Spec.assertBool s (Foldable.all isCast taken) ("the Talisman cast in every seed, " <> show method <> ": " <> show taken)
            kept <- traverse (searchedAt s (budget method) Weights.neutral petal) [1 .. 8]
            Spec.assertEqWith s ("the Petal kept in every seed, " <> show method) kept (Action.Pass <$ kept)

        Spec.it s "CR 601.2g the search bot with three lands of two colors casts Fearless Swashbuckler in its last main phase, and has it on the battlefield by the end of a turn begun with it in hand, flat or by an information-set tree" $ do
          let budget method = PlayOptions.budget {SearchBudget.method = method}
              swashbuckling lands = holding s registry "Fearless Swashbuckler" lands "Island"
          after <- swashbuckling ["Riverpyre Verge", "Riverpyre Verge", "Spirebluff Canal"] Phase.PostcombatMain
          -- Blue from all three Canals pays no {R}, so each color matters.
          before <- swashbuckling (replicate 3 "Spirebluff Canal") S.precombatMain
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            taken <- traverse (searchedAt s (budget method) Weights.neutral after) [1 .. 16]
            Spec.assertBool s (Foldable.all isCast taken) ("the Swashbuckler cast in every seed, " <> show method <> ": " <> show taken)
            played <- traverse (alicesTurn s "Fearless Swashbuckler" (budget method) (Asked.game before)) [1 .. 8]
            Spec.assertEqWith s ("the Swashbuckler on the battlefield, three lands tapped, in every seed, " <> show method) played (Just (True, 3) <$ played)

        Spec.it s "CR 602.2b paying a mana ability's own cost, the search bot and a playout keep the mana the spell needs: Boulderfall beside Nykthos, Shrine to Nyx, Sprouting Thrinax beside Rakdos Signet"
          . Foldable.for_
            [ ("Boulderfall", ["Mountain", "Mountain", "Nykthos, Shrine to Nyx", "Forest", "Forest", "Forest", "Arbor Colossus", "Kalonian Tusker"]),
              -- Nykthos adds more than its {2} and the spell's cost together.
              ("Nessian Game Warden", ["Mountain", "Nykthos, Shrine to Nyx", "Forest", "Arbor Colossus", "Arbor Colossus", "Kalonian Tusker"]),
              ("Sprouting Thrinax", ["Forest", "Rakdos Signet", "Island"])
            ]
          $ \(card, permanents) -> do
            gs <- castingAtLife s registry [card] permanents [] 20
            Foldable.for_ [True, False] $ \seated -> do
              paid <- traverse (castPaid s seated gs) [1 .. 16]
              Spec.assertEqWith s (card <> " on the stack in every seed, " <> (if seated then "the search bot's seat" else "a playout")) paid (True <$ paid)

        Spec.it s "CR 118.3 paying for Shivan Gorge's {2}{R}, {T} ability, the search bot and a playout tap its three Mountains and not the Gorge for mana" $ do
          gs <- castingAtLife s registry [] ["Shivan Gorge", "Mountain", "Mountain", "Mountain"] [] 20
          Foldable.for_ [True, False] $ \seated -> do
            paid <- traverse (castPaid s seated gs) [1 .. 16]
            Spec.assertEqWith s ("the ability on the stack in every seed, " <> (if seated then "the search bot's seat" else "a playout")) paid (True <$ paid)

        Spec.it s "CR 702.107a the search bot keeps its Salt Road Patrol untapped rather than outlast it before Bob's Summit Prowler and Glacial Stalker attack, and outlasts it before no creature, flat or by an information-set tree" $ do
          let budget method = PlayOptions.budget {SearchBudget.method = method}
          facing <- outlasting s registry ["Summit Prowler", "Glacial Stalker"]
          alone <- outlasting s registry []
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            kept <- traverse (searchedAt s (budget method) Weights.neutral facing) [1 .. 8]
            Spec.assertEqWith s ("a pass in every seed, " <> show method) kept (Action.Pass <$ kept)
            taken <- traverse (searchedAt s (budget method) Weights.neutral alone) [1 .. 8]
            Spec.assertBool s (Foldable.all isActivation taken) ("outlasted in every seed, " <> show method <> ": " <> show taken)

        Spec.it s "CR 502.3 an activation exposes a creature it taps on its controller's own turn, before an opponent's creature: Salt Road Patrol's or Llanowar Behemoth's, not Icy Manipulator's" $ do
          let exposing permanents creatures active = do
                gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (S.battlefield S.alice (fmap (\name -> S.settled name name) permanents <> replicate 2 (S.cardSetup "Plains")) :| [S.battlefield S.bob (fmap (\name -> S.settled name name) creatures)]) S.alice Phase.PostcombatMain)
                asked <- alicesPriority s gs
                let world = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.activePlayer = active}}
                pure $ case Asked.prompt asked of
                  Prompt.ChooseAction _ pid menu -> fmap (Search.exposes pid world) (filter isActivation menu)
                  _ -> []
          patrol <- exposing ["Salt Road Patrol"] ["Summit Prowler"] S.alice
          Spec.assertEqWith s "the Patrol tapping itself" patrol [True]
          behemoth <- exposing ["Llanowar Behemoth"] ["Summit Prowler"] S.alice
          Spec.assertEqWith s "the Behemoth tapping a creature" behemoth [True]
          icy <- exposing ["Icy Manipulator"] ["Summit Prowler"] S.alice
          Spec.assertEqWith s "the Manipulator, no creature" icy [False]
          unopposed <- exposing ["Salt Road Patrol"] ["Icy Manipulator"] S.alice
          Spec.assertEqWith s "the Patrol before no creature" unopposed [False]
          away <- exposing ["Salt Road Patrol"] ["Summit Prowler"] S.bob
          Spec.assertEqWith s "the Patrol on Bob's turn, untapping before his next" away [False]

        Spec.it s "CR 303.4a the search bot casts Wild Growth on its own Forest, not the opponent's, flat or by an information-set tree" $ do
          asked <- holdingAfterCombat s registry "Wild Growth" "Forest"
          let gs = Asked.game asked
              own = Set.fromList (fmap Recipient.ToObject (filter (\oid -> Projection.View.controllerOf oid gs == Just S.alice) (Set.toList (GameState.battlefield gs))))
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            taken <- traverse (linedIn s 1 PlayOptions.budget {SearchBudget.method = method} gs) [1 .. 8]
            Spec.assertBool s (Foldable.all (maybe False ((\at -> not (Set.null at) && Set.isSubsetOf at own) . recipientsOf)) taken) ("Alice's Forest in every seed, " <> show method <> ": " <> show taken)

        Spec.it s "CR 303.4a the search bot casting Hero's Resolve enchants its own Grizzly Bears, not the opponent's, flat or by an information-set tree" $ do
          (gs, bears) <- resolveAtBears s registry
          Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
            taken <- Maybe.catMaybes <$> traverse (linedIn s 1 (convinced method) gs) [1 .. 6]
            Spec.assertBool s (not (Foldable.null taken)) ("cast in some seed, " <> show method)
            Spec.assertEqWith s ("Alice's Bears, " <> show method) (fmap recipientsOf taken) (Set.singleton (Recipient.ToCreature bears) <$ taken)

        Spec.it s "an action's lead over passing stands where it is a standard error or more, a land play's on any, and the scores compared are of the rounds every option was played out in" $ do
          let standing = Search.unconvincing 1
              rolling = Search.Acted Action.RollPlanarDie
          Spec.assertEqWith s "a lead in every world" (standing rolling [0, 0] [1, 3]) [1, 3]
          Spec.assertEqWith s "a lead in one world, a loss in the other" (standing rolling [0, 0] [-2, 5]) [0, 0]
          Spec.assertEqWith s "a land play's" (standing (Search.Acted (Action.Play Search.unseenSlot Nothing)) [0, 0] [-2, 5]) [-2, 5]
          let choices :: NonEmpty.NonEmpty (Int, Action.Action)
              choices = (0, Action.Pass) :| [(1, Action.PutCompanionIntoHand), (2, Action.RollPlanarDie)]
              scores :: Map.Map Int (Seq.Seq Integer)
              scores = Map.fromList [(0, Seq.fromList [0, 0]), (1, Seq.fromList [2, 9]), (2, Seq.fromList [3])]
          taken <- either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.settling (convinced SearchMethod.Flat) Search.Acted scores choices) (S.seeded 1))
          Spec.assertEqWith s "the best over the first round, the second cut short" taken Action.RollPlanarDie

        Spec.it s "the options leading after a budget's samples are played out further, the luckiest of them overtaken by the steadiest" $ do
          gs <- castingAtLife s registry [] [] [] 20
          let choices :: NonEmpty.NonEmpty Action.Action
              choices = Action.Pass :| [Action.PutCompanionIntoHand, Action.RollPlanarDie]
              -- A pass scores 0, the companion 9 then 0, the die 3.
              play _ tallies (index, _) = pure (Map.insertWith (flip (<>)) index (Seq.singleton (if index == 0 then 0 else if index == 2 then 3 else if Map.member index tallies then 0 else 9)) tallies)
              chosen finals = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.contested PlayOptions.budget {SearchBudget.samples = 1, SearchBudget.finals = finals, SearchBudget.margin = 0} (pure False) (pure gs) play id Map.empty choices Search.Acted) (S.seeded 1))
          lucky <- chosen 0
          Spec.assertEqWith s "after one sample" lucky Action.PutCompanionIntoHand
          steady <- chosen 4
          Spec.assertEqWith s "after four more" steady Action.RollPlanarDie

        Spec.it s "the search bot making a mistake at every decision takes the option scored next below the best: no attack on an opponent at 1 life who has nothing untapped" $ do
          (_, asked) <- openAttack s registry
          declared <- traverse (searchedMaking s 100 asked) [1 .. 4]
          Spec.assertBool s (Foldable.all Foldable.null declared) ("held back in every seed: " <> show declared)

        Spec.it s "parun play's bot seats each search at their own budget: the seat making a mistake at every decision holds back, the other attacking" $ do
          (pid, asked) <- openAttack s registry
          let seat = PlayerId.unwrap pid + 1
              other = seat + 1
              mistaken = (PlayOptions.budget {SearchBudget.turns = 1000, SearchBudget.mistakes = 100}, Weights.neutral)
              answered bots seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Command.answerer (S.fixtureRegistry []) (const (pure Nothing)) (pure Nothing) (const (pure ())) (pure Map.empty) Search.unkept (pure ()) Search.unhurried (pure PlayOptions.none {PlayOptions.bots = Map.fromList bots}) Search.known seat) asked) (S.seeded seed))
          careful <- traverse (answered [(seat, PlayOptions.bot), (other, mistaken)]) [1 .. 4]
          careless <- traverse (answered [(seat, mistaken), (other, PlayOptions.bot)]) [1 .. 4]
          Spec.assertBool s (not (Foldable.any Foldable.null careful)) ("attacked in every seed at its own budget: " <> show careful)
          Spec.assertBool s (Foldable.all Foldable.null careless) ("held back in every seed at its own budget: " <> show careless)

        Spec.it s "the search bot blocks a lone attacker at 1 life" $ do
          (gs, (decider, pid, blockers, attackers)) <- capturing s registry 3 "a declaration of blockers against one attacker" $ \asked -> case Asked.prompt asked of
            Prompt.DeclareBlockers decider pid blockers attackers | Foldable.length attackers == 1 && Search.firstBlocks pid (Asked.game asked) && Search.searchable asked decider pid (Search.blocks blockers) -> Just (Asked.game asked, (decider, pid, blockers, attackers))
            _ -> Nothing
          declared <- traverse (searched s (Asked.MkAsked [] (atOneLife pid gs) (Prompt.DeclareBlockers decider pid blockers attackers))) [1 .. 4]
          Spec.assertBool s (Foldable.all (\declaration -> Foldable.all (\attacker -> Foldable.any (Set.member attacker) (Map.elems declaration)) attackers) declared) "blocked in every seed"

        Spec.it s "the search bot blocks both of two attackers with three creatures at 2 life, past the declarations it searches exhaustively" $ do
          (gs, decider, pid, blockers, attackers) <- maybe (Spec.assertFailure s "no declaration of blockers") pure . untilBlocks . State.runStateT Engine.resumeTurnBasedAction =<< twoIntoThree s registry
          Spec.assertBool s ((Foldable.length attackers + 1) ^ Foldable.length blockers > Search.widest) "past the exhaustive declarations"
          declared <- traverse (searched s (Asked.MkAsked [] gs (Prompt.DeclareBlockers decider pid blockers attackers))) [1 .. 4]
          Spec.assertBool s (Foldable.all (\declaration -> Foldable.all (\attacker -> Foldable.any (Set.member attacker) (Map.elems declaration)) attackers) declared) ("both blocked in every seed: " <> show declared)

        Spec.it s "the search bot at 20 life lets a Spined Wurm through rather than throw a Raging Goblin away, and at 10 blocks it" $ do
          let declaring life = do
                (gs, decider, pid, blockers, attackers) <- facingBlocks s registry life ["Spined Wurm"] ["Raging Goblin"] [] []
                traverse (searchedAt s (fst PlayOptions.bot) Weights.neutral (Asked.MkAsked [] gs (Prompt.DeclareBlockers decider pid blockers attackers))) [1 .. 8]
          healthy <- declaring 20
          Spec.assertEqWith s "no block in any seed" healthy (Map.empty <$ healthy)
          pressed <- declaring 10
          Spec.assertBool s (not (Foldable.any Map.null pressed)) ("blocked in every seed: " <> show pressed)

        Spec.it s "a block is thrifty unless it loses a card for life alone, at a life total in no danger" $ do
          -- The blockers left in the declaration of all of them on the first
          -- attacker, or Nothing where it is dropped.
          let table :: [(String, Integer, [String], [String], [String], [String], Maybe Int)]
              table =
                [ ("a Goblin before a Wurm", 20, ["Spined Wurm"], ["Raging Goblin"], [], [], Just 0),
                  ("at 11 life, 6 once hit", 11, ["Spined Wurm"], ["Raging Goblin"], [], [], Just 0),
                  ("at 10 life, 5 once hit", 10, ["Spined Wurm"], ["Raging Goblin"], [], [], Just 1),
                  ("a trade", 20, ["Grizzly Bears"], ["Grizzly Bears"], [], [], Just 1),
                  ("a gang that kills the Wurm", 20, ["Spined Wurm"], ["Grizzly Bears", "Grizzly Bears"], [], [], Just 2),
                  ("CR 702.16e a White Knight before a black creature", 20, ["Gravedigger"], ["White Knight"], [], [], Just 1),
                  ("CR 603.6c a Doomed Traveler that leaves a Spirit", 20, ["Spined Wurm"], ["Doomed Traveler"], [], [], Just 1),
                  ("CR 701.19a a Drudge Skeletons that may regenerate", 20, ["Spined Wurm"], ["Drudge Skeletons"], ["Swamp"], [], Just 1),
                  ("a Drudge Skeletons without the mana", 20, ["Spined Wurm"], ["Drudge Skeletons"], [], [], Just 0),
                  ("a Bears with a Giant Growth to cast", 20, ["Spined Wurm"], ["Grizzly Bears"], ["Forest"], ["Giant Growth"], Just 1),
                  ("CR 702.29a a Goblin with a Barkhide Mauler to cycle", 20, ["Spined Wurm"], ["Raging Goblin"], ["Forest", "Forest"], ["Barkhide Mauler"], Just 0),
                  ("a Goblin beside a Wall of Stone, which stays", 20, ["Spined Wurm"], ["Raging Goblin", "Wall of Stone"], [], [], Just 1),
                  ("CR 509.1c a Goblin a Prized Unicorn has block", 20, ["Prized Unicorn"], ["Raging Goblin"], [], [], Just 1),
                  ("CR 702.111b a Goblin a Wall of Stone needs beside it to block menace", 20, ["Boggart Brute"], ["Raging Goblin", "Wall of Stone"], [], [], Nothing)
                ]
          Foldable.for_ table $ \(what, life, attacking, blocking, lands, hand, expected) -> do
            (gs, _, pid, blockers, attackers) <- facingBlocks s registry life attacking blocking lands hand
            let declared = Map.fromList (fmap (\(blocker, _) -> (blocker, Set.fromList (take 1 attackers))) blockers)
            Spec.assertEqWith s (what <> ", offered") (Foldable.length blockers) (Foldable.length blocking)
            Spec.assertEqWith s what (fmap Foldable.length (Maybe.listToMaybe (Search.thrifty pid gs [declared]))) expected

        Spec.it s "the greedy policy plays a land where it may, else casts a permanent spell" $ do
          let greedily asked seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.greedy (S.fixtureRegistry [])) asked) (S.seeded seed))
          (_, landed) <- capturing s registry 3 "a menu offering a land play" $ \asked -> case Asked.prompt asked of
            Prompt.ChooseAction _ _ menu | Foldable.any isPlay menu && Foldable.any isCast menu -> Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Asked.prompt asked))
            _ -> Nothing
          played <- traverse (greedily landed) [1 .. 4]
          Spec.assertBool s (Foldable.all isPlay played) ("a land played in every seed: " <> show played)
          (_, casting) <- capturing s registry 3 "a menu offering a cast and no land play" $ \asked -> case Asked.prompt asked of
            Prompt.ChooseAction _ _ menu | Foldable.any isCast menu && not (Foldable.any isPlay menu) -> Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Asked.prompt asked))
            _ -> Nothing
          cast <- traverse (greedily casting) [1 .. 4]
          Spec.assertBool s (Foldable.all isCast cast) ("a spell cast in every seed: " <> show cast)

        Spec.it s "a menu's land plays are read without the actions after the first cast" $ do
          (_, menu) <- capturing s registry 3 "a menu offering a land play" $ \asked -> case Asked.prompt asked of
            Prompt.ChooseAction _ _ menu | Foldable.any isPlay menu && Foldable.any isCast menu -> Just (Asked.game asked, menu)
            _ -> Nothing
          let lands = filter isPlay menu
              unread = takeWhile (not . isCast) menu <> take 1 (filter isCast menu) <> error "read past the first cast"
          Spec.assertEqWith s "every land play of the menu" (Search.landPlays menu) (NonEmpty.nonEmpty lands)
          Spec.assertEqWith s "and the rest of it unread" (Search.landPlays unread) (NonEmpty.nonEmpty lands)

        Spec.it s "the greedy policy leaves a spell with no permanent type to the random pick" $ do
          bear <- S.printingOf s registry "Grizzly Bears"
          growth <- S.printingOf s registry "Giant Growth"
          forest <- S.printingOf s registry "Forest"
          let deck = Deck.fromCards (Map.fromList [(bear, 6), (growth, 6), (forest, 8)])
          (_, instant) <- capturingIn s (deck :| [deck]) 3 "a menu offering only a cast with no permanent type" $ \asked -> case Asked.prompt asked of
            Prompt.ChooseAction _ _ menu
              | Foldable.any isCast menu && not (Foldable.any isPlay menu) && Foldable.all (\action -> not (isCast action) || notPermanent (Asked.game asked) action) menu ->
                  Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Asked.prompt asked))
            _ -> Nothing
          chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.greedy (S.fixtureRegistry [])) instant) (S.seeded seed))) [1 .. 8]
          Spec.assertBool s (Foldable.elem Action.Pass chosen) ("passed in some seed: " <> show chosen)

        Spec.it s "an effect's polarity toward its target slot, by the card behind each arm" $ do
          let table =
                [ ("Lightning Bolt", "target", Just Polarity.Type.Harms),
                  ("Murder", "target", Just Polarity.Type.Harms),
                  ("Counterspell", "spell", Just Polarity.Type.Harms),
                  ("Downpour", "target", Just Polarity.Type.Harms),
                  ("Blatant Thievery", "target", Just Polarity.Type.Harms),
                  ("Unsummon", "target", Just Polarity.Type.Harms),
                  ("Ashen Powder", "target", Just Polarity.Type.Helps),
                  ("Giant Growth", "target", Just Polarity.Type.Helps),
                  ("Disfigure", "target", Just Polarity.Type.Harms),
                  ("Critical Hit", "target", Just Polarity.Type.Helps),
                  ("Battlegrowth", "target", Just Polarity.Type.Helps),
                  ("Blight Rot", "target", Just Polarity.Type.Harms),
                  ("Ancestral Recall", "target", Just Polarity.Type.Helps),
                  ("Natural Spring", "target", Just Polarity.Type.Helps),
                  ("Final Punishment", "target", Just Polarity.Type.Harms),
                  ("Dreadwaters", "target", Just Polarity.Type.Harms),
                  ("Deception", "target", Just Polarity.Type.Harms),
                  ("Lightning Bolt", "other", Nothing)
                ]
          Foldable.for_ table $ \(name, slot, expected) -> do
            card <- S.cardOf s registry name
            let effects = Engine.Modal.allEffects (Face.spell (NonEmpty.head (Card.Type.faces card)))
            Spec.assertEqWith s (name <> "'s " <> slot) (Polarity.slotPolarity (SlotName.MkSlotName (Text.pack slot)) effects) expected

        Spec.it s "CR 303.4a an Aura's polarity toward what it enchants, by the static ability behind each arm" $ do
          let table =
                [ ("Hero's Resolve", Just Polarity.Type.Helps),
                  ("Holy Strength", Just Polarity.Type.Helps),
                  ("Weakness", Just Polarity.Type.Harms),
                  ("Pacifism", Just Polarity.Type.Harms),
                  ("Claustrophobia", Just Polarity.Type.Harms),
                  ("Control Magic", Just Polarity.Type.Harms),
                  ("Grizzly Bears", Nothing)
                ]
          Foldable.for_ table $ \(name, expected) -> do
            card <- S.cardOf s registry name
            Spec.assertEqWith s name (Polarity.enchantPolarity (NonEmpty.head (Card.Type.faces card))) expected

        Spec.it s "CR 303.4a the polar policy enchants its own creature with Hero's Resolve and the opponent's with Weakness" $ do
          aiming s registry "Plains" "Hero's Resolve" (==)
          aiming s registry "Swamp" "Weakness" (/=)

        Spec.it s "the polar policy aims a harmful spell's targets at the chooser's opponent" $
          aiming s registry "Mountain" "Lightning Bolt" (/=)

        Spec.it s "the polar policy aims a helpful spell's targets at the chooser's own side" $
          aiming s registry "Mountain" "Giant Growth" (==)

        Spec.it s "the classified policy chooses the mode whose targets its effect favours" $ do
          -- Boros Charm's caster controls no creature, so its double strike
          -- helps only an opponent's bear and its indestructible names no slot:
          -- the 4 damage to a player is the one mode a target favours.
          charm <- S.printingOf s registry "Boros Charm"
          mountain <- S.printingOf s registry "Mountain"
          plains <- S.printingOf s registry "Plains"
          bears <- fmap snd <$> BotSpec.bears s registry
          let caster = Deck.fromCards (Map.fromList [(charm, 12), (mountain, 12), (plains, 12)])
          (_, asked :: Asked.Asked GameState.GameState (Seq.Seq ModeIndex.ModeIndex)) <- capturingIn s (caster :| [NonEmpty.last bears]) 3 "Boros Charm's modes with a creature to target" $ \asked -> case Asked.prompt asked of
            Prompt.ChooseModes decider chooser oid legal selection
              | Set.member (ModeIndex.MkModeIndex 2) legal -> Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseModes decider chooser oid legal selection))
            _ -> Nothing
          chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.classified (S.fixtureRegistry [])) asked) (S.seeded seed))) [1 .. 8]
          Spec.assertEqWith s "the damage mode in every seed" chosen (Seq.singleton (ModeIndex.MkModeIndex 0) <$ chosen)

        Spec.it s "the classified policy pays to keep its own spell from being countered" $ do
          asked <- forceSpiked s registry
          chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.classified (S.fixtureRegistry [])) asked) (S.seeded seed))) [1 .. 8]
          Spec.assertEqWith s "paid in every seed" chosen (PaymentDecision.Pays <$ chosen)

        Spec.it s "the tactical policy casts its dearest permanent spell, and no Aura with nothing it favours to enchant" $ do
          both <- castingAtLife s registry ["Grizzly Bears", "Craw Wurm"] (replicate 6 "Forest") [] 20
          cast <- tactically s both (\_ prompt answer -> case (prompt, answer) of (Prompt.ChooseAction _ pid _, Action.Cast _ name _) | pid == S.alice -> Just name; _ -> Nothing)
          Spec.assertEqWith s "the Craw Wurm in every seed" (fmap (take 1) cast) ([CardName.MkCardName (Text.pack "Craw Wurm")] <$ cast)
          alone <- castingAtLife s registry ["Pacifism"] ["Plains", "Plains", "Grizzly Bears"] [] 20
          enchanting <- tactically s alone (\_ prompt answer -> case (prompt, answer) of (Prompt.ChooseAction {}, Action.Cast {}) -> Just (); _ -> Nothing)
          Spec.assertEqWith s "no Pacifism in any seed" enchanting ([] <$ enchanting)

        Spec.it s "CR 601.2c the tactical policy aims damage at the player it kills, else at the creature worth most it kills" $ do
          let aimedAt life = do
                gs <- castingAtLife s registry ["Lightning Bolt"] ["Mountain"] ["Elvish Mystic", "Grizzly Bears", "Craw Wurm"] life
                aims <- tactically s gs (\world prompt answer -> case prompt of Prompt.ChooseTargets {} -> Just (foldMap (Set.map (fmap (\oid -> ProjectedCharacteristics.names (Projection.project oid world)) . Recipient.objectOf)) answer); _ -> Nothing)
                pure (Set.fromList (Foldable.concat aims))
          healthy <- aimedAt 20
          Spec.assertEqWith s "the Grizzly Bears at 20 life" healthy (Set.singleton (Set.singleton (Just (Set.singleton (CardName.MkCardName (Text.pack "Grizzly Bears"))))))
          dying <- aimedAt 3
          Spec.assertEqWith s "the player at 3 life" dying (Set.singleton (Set.singleton Nothing))

        Spec.it s "CR 603.5 the tactical policy mostly takes the may its own permanent offers" $ do
          gs <- castingAtLife s registry ["Borderland Ranger"] (replicate 3 "Forest") [] 20
          taken <- Foldable.concat <$> tactically s gs (\_ prompt answer -> case prompt of Prompt.ChooseOptional {} -> Just answer; _ -> Nothing)
          Spec.assertEqWith s "asked in every seed" (Foldable.length taken) 24
          Spec.assertBool s (Foldable.length (filter (== OptionalDecision.Exercises) taken) >= 18) ("taken three times in four: " <> show taken)

        Spec.it s "CR 601.2b the tactical policy announces the greatest X its mana pays" $ do
          gs <- castingAtLife s registry ["Blaze"] (replicate 5 "Mountain") [] 20
          announced <- tactically s gs (\_ prompt answer -> case prompt of Prompt.ChooseX {} -> Just answer; _ -> Nothing)
          Spec.assertBool s (Foldable.any (not . Foldable.null) announced) "Blaze cast in some seed"
          Spec.assertEqWith s "4 whenever asked" (Foldable.concat announced) (XDecision.Announces 4 <$ Foldable.concat announced)

        Spec.it s "CR 601.2d the tactical policy divides damage to destroy the creatures it can" $ do
          let named = Just . Set.singleton . CardName.MkCardName . Text.pack
              dividedAmong creatures = do
                gs <- castingAtLife s registry ["Arc Lightning"] (replicate 3 "Mountain") creatures 20
                Foldable.concat <$> tactically s gs (\world prompt answer -> case prompt of Prompt.ChooseDivision {} -> Just (Map.mapKeys (fmap (\oid -> ProjectedCharacteristics.names (Projection.project oid world)) . Recipient.objectOf) answer); _ -> Nothing)
          both <- dividedAmong ["Elvish Mystic", "Grizzly Bears"]
          Spec.assertBool s (not (Foldable.null both)) "divided in some seed"
          Spec.assertEqWith s "1 to the Elvish Mystic and 2 to the Grizzly Bears" both (Map.fromList [(named "Elvish Mystic", 1), (named "Grizzly Bears", 2)] <$ both)
          one <- dividedAmong ["Hill Giant", "Grizzly Bears"]
          Spec.assertBool s (not (Foldable.null one)) "divided beside a Hill Giant in some seed"
          Spec.assertEqWith s "2 to the Grizzly Bears it destroys, not to the Hill Giant it cannot" one (Map.fromList [(named "Hill Giant", 1), (named "Grizzly Bears", 2)] <$ one)

        Spec.it s "CR 601.2d the tactical policy distributes all of the counters it may distribute up to" $ do
          gs <- castingAtLife s registry ["Chaplain's Blessing"] ["Plains", "Lathiel, the Bounteous Dawn", "Grizzly Bears"] [] 20
          given <- Foldable.concat <$> tactically s gs (\_ prompt answer -> case prompt of Prompt.ChooseDivision {} -> Just (Foldable.sum answer); _ -> Nothing)
          Spec.assertBool s (not (Foldable.null given)) "distributed in some seed"
          Spec.assertEqWith s "5 whenever asked" given (5 <$ given)

        Spec.it s "CR 608.2d the tactical policy returns its own permanent worth least, a tapped land and not the one asking" $ do
          let returnedTo hand lands = do
                gs <- castingAtLife s registry hand lands [] 20
                Foldable.concat <$> tactically s gs (\world prompt answer -> case prompt of Prompt.ChoosePermanent {} -> Just (ProjectedCharacteristics.names (Projection.project answer world), fmap Object.tapped (Engine.Game.lookupObject answer world)); _ -> Nothing)
              plains tapped = (Set.singleton (CardName.MkCardName (Text.pack "Plains")), Just tapped)
          skyfisher <- returnedTo ["Kor Skyfisher"] ["Craw Wurm", "Plains", "Plains", "Plains"]
          Spec.assertEqWith s "a tapped Plains to Kor Skyfisher in every seed" skyfisher (replicate 24 (plains TapState.Tapped))
          garrison <- returnedTo ["Boros Garrison"] ["Plains"]
          Spec.assertEqWith s "the Plains to Boros Garrison in every seed" garrison (replicate 24 (plains TapState.Untapped))
          wurm <- returnedTo ["Shivan Wurm"] (["Grizzly Bears", "Forest"] <> replicate 4 "Mountain")
          Spec.assertEqWith s "the Grizzly Bears to Shivan Wurm in every seed" wurm (replicate 24 (Set.singleton (CardName.MkCardName (Text.pack "Grizzly Bears")), Just TapState.Untapped))

        Spec.it s "CR 601.2h the tactical policy taps a Blood token and discards before sacrificing it, so no activation is reversed" $ do
          gs <- castingAtLife s registry ["Voldaren Epicure", "Mountain", "Mountain"] ["Mountain", "Mountain"] [] 20
          ordered <- Foldable.concat <$> tactically s gs (\_ prompt answer -> case prompt of Prompt.OrderCostComponents _ _ parts -> Just (Foldable.concatMap (Foldable.toList . snd . List.genericIndex parts) answer); _ -> Nothing)
          Spec.assertBool s (not (Foldable.null ordered)) "a Blood activated in some seed"
          Spec.assertEqWith s "the sacrifice last" (fmap (take 1 . reverse) ordered) ([CostComponent.SacrificeThis] <$ ordered)

        Spec.it s "CR 603.3b the tactical policy has Hero of Bladehold's tokens made before its battle cry resolves" $ do
          let stocked seat = seat {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Plains"))}
          built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (stocked (S.battlefield S.alice [S.settled "hero" "Hero of Bladehold"]) :| [stocked (S.battlefield S.bob [])]) S.alice S.precombatMain)
          let gs = built {GameState.turn = (GameState.turn built) {TurnRegisters.priority = Just S.alice}}
          lives <- tactically s gs (\world _ _ -> fmap Player.life (Map.lookup S.bob (GameState.players world)))
          Spec.assertEqWith s "7 damage in every seed" (fmap (Foldable.minimum . (20 :)) lives) (13 <$ lives)

        Spec.it s "CR 701.9b the search bot discards a prompt it does not search by its playouts' policy, the land beyond the sixth" $ do
          gs <- castingAtLife s registry ["Grizzly Bears", "Forest", "Craw Wurm"] (replicate 6 "Forest") [] 20
          let hand = handIds gs S.alice
          discarded <- traverse (searchedAt s (convinced SearchMethod.Flat) Weights.neutral (Asked.MkAsked [] gs (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice hand 1 Seq.empty))) [1 .. 8]
          Spec.assertEqWith s "the Forest in every seed" discarded (take 1 (drop 1 hand) <$ discarded)

        Spec.it s "a greedy playout plays a land at the decision it restarts" $ do
          (gs, pid) <- capturing s registry 3 "a menu offering a land play" $ \asked -> case Asked.prompt asked of
            Prompt.ChooseAction decider pid menu | Foldable.any isPlay menu && Search.searchable asked decider pid (Search.options pid (Asked.game asked) menu) -> Just (Asked.game asked, pid)
            _ -> Nothing
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 3, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Greedy, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
              lands = Weights.MkWeights {Weights.ours = zero {Features.lands = 1}, Weights.theirs = zero}
              before =
                toInteger
                  ( Foldable.length
                      (filter (\oid -> (Projection.View.controllerOf oid gs == Just pid) && Set.member CardType.Land (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (Set.toList (GameState.battlefield gs)))
                  )
          scores <- traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.rollout (S.fixtureRegistry []) budget lands (pure ()) Engine.resumePriority pid [] gs) (S.seeded n))) [1 .. 8]
          Spec.assertEqWith s "a land more in every seed" scores ((before + 1) <$ scores)

-- The first targets announced for `spell` from turn 3 on whose every slot
-- offers recipients on both sides, in a game of decks of bears, `land` and `spell`,
-- answered by Search.polar in eight seeds: every target chosen lies on a side
-- `related` to the chooser.
aiming :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> (PlayerId.PlayerId -> PlayerId.PlayerId -> Bool) -> m ()
aiming s registry land spell related = do
  bear <- S.printingOf s registry "Grizzly Bears"
  cast <- S.printingOf s registry spell
  source <- S.printingOf s registry land
  forest <- S.printingOf s registry "Forest"
  let deck = Deck.fromCards (Map.fromList [(bear, 16), (cast, 4), (source, 4), (forest, 8)])
      side gs recipient = Foldable.asum [Recipient.playerOf recipient, (\x -> Projection.View.controllerOf x gs) =<< Recipient.objectOf recipient]
      both gs chooser legal = Foldable.any (\r -> side gs r == Just chooser) legal && Foldable.any (maybe False (/= chooser) . side gs) legal
      named gs oid = Set.member (CardName.MkCardName (Text.pack spell)) (ProjectedCharacteristics.names (Projection.project oid gs))
  (gs, (chooser, asked :: Asked.Asked GameState.GameState (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)))) <- capturingIn s (deck :| [deck]) 3 ("targets for " <> spell <> " on both sides") $ \asked -> case Asked.prompt asked of
    Prompt.ChooseTargets decider chooser oid slots
      | named (Asked.game asked) oid && Foldable.all (both (Asked.game asked) chooser . snd) slots ->
          Just (Asked.game asked, (chooser, Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseTargets decider chooser oid slots)))
    _ -> Nothing
  chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.polar (S.fixtureRegistry [])) asked) (S.seeded seed))) [1 .. 8]
  let sides = do
        answer <- chosen
        recipient <- foldMap Set.toList (Map.elems answer)
        pure (side gs recipient)
  Spec.assertBool s (not (Foldable.null sides) && Foldable.all (maybe False (related chooser)) sides) ("every target on the side wanted: " <> show sides)

-- Seat 1's first priority decision with a choice from turn 3 on, in a seeded
-- game of the bears decks, the random bot in both seats: the game as asked
-- and the menu offered.
decision :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, [Action.Action])
decision s registry = capturing s registry 5 "a decision" $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction decider pid menu
    | pid == S.alice && Search.searchable asked decider pid (Search.options pid (Asked.game asked) menu) -> Just (Asked.game asked, menu)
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
            heldBears world = toRational (Foldable.length (filter (== bear) (printingsOf world (filter (\x -> Foldable.elem x (handIds gs S.bob)) (Search.unseen Search.blank viewer gs S.bob)))))
            mean weighed = Foldable.sum (fmap (\(w, world) -> w * heldBears world) weighed) / Foldable.sum (fmap fst weighed)
        candidates <- traverse (played (Search.sample Search.known Search.blank viewer gs)) [1 .. 32]
        unweighed <- traverse (\(world, n) -> fmap (\w -> (w, world)) (played (Search.plausibility Search.known Search.blank viewer [] gs world) n)) (zip candidates [1 ..])
        weighed <- traverse (\(world, n) -> fmap (\w -> (w, world)) (played (Search.plausibility Search.known Search.blank viewer plays gs world) n)) (zip candidates [1 ..])
        Spec.assertEqWith s "every weight, no play watched" (fmap fst unweighed) (1 <$ candidates)
        Monad.when kept $ do
          Spec.assertBool s (Foldable.all ((> 0) . fst) weighed) ("every world weighed above 0: " <> show (fmap (fromRational . fst) weighed :: [Double]))
          let unoffered = fmap (\(pid, past, action) -> (pid, past, Identity.runIdentity (ObjectIds.action (const (pure Search.unseenSlot)) action))) plays
          never <- traverse (\(world, n) -> played (Search.plausibility Search.known Search.blank viewer unoffered gs world) n) (zip candidates [1 ..])
          Spec.assertEqWith s "every weight, each play's action naming an object its menu does not offer" never (0 <$ candidates)
        Spec.assertBool s (mean weighed < mean unweighed) ("the Grizzly Bears held, weighed by the play (" <> show (fromRational (mean weighed) :: Double) <> ") fewer than not (" <> show (fromRational (mean unweighed) :: Double) <> ")")
        let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 0, SearchBudget.prompts = 0, SearchBudget.candidates = 32, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
            dealt watched = played (Search.worlds budget Search.known Search.blank watched viewer gs >>= Monad.replicateM 200) 1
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
              Search.searchable asked decider pid (Search.options pid (Asked.game asked) menu),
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
-- decks from seed 5 watched by Search.remembering, the random bot in both
-- seats: the game as asked and the memories kept then.
recalling :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, Map.Map PlayerId.PlayerId Search.Memory)
recalling s registry =
  let lifted :: Registry.Registry (State.StateT (Map.Map PlayerId.PlayerId Search.Memory, Maybe (GameState.GameState, Map.Map PlayerId.PlayerId Search.Memory)) m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      capture :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play (State.StateT (Map.Map PlayerId.PlayerId Search.Memory, Maybe (GameState.GameState, Map.Map PlayerId.PlayerId Search.Memory)) m))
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
        (_, (_, taken)) <- State.runStateT (Game.run Program.foldProgramM lifted GameSettings.plain Limits.standard [Search.remembering (\f -> State.modify' (\(memories, taken) -> let kept = f memories in seq kept (kept, taken)))] (Map.fromList [(Command.idOf 1, capture), (Command.idOf 2, capture)]) (S.seeded 5) Map.empty Nothing (Command.seated 1 decks)) (Map.empty, Nothing)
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

-- A declaration of attackers from turn 3 on, every opponent of its declarer
-- at 1 life with every permanent tapped: the declarer and the prompt.
openAttack :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (PlayerId.PlayerId, Asked.Asked GameState.GameState [ObjectId.ObjectId])
openAttack s registry = do
  (gs, (decider, pid, candidates)) <- capturing s registry 3 "a declaration of attackers" $ \asked -> case Asked.prompt asked of
    Prompt.DeclareAttackers decider pid candidates | Search.searchable asked decider pid (Search.attacks candidates) -> Just (Asked.game asked, (decider, pid, candidates))
    _ -> Nothing
  let world = othersAtOneLife pid gs {GameState.objects = Map.map (\o -> if Object.owner o /= pid && Object.zone o == Zone.Battlefield then o {Object.tapped = TapState.Tapped} else o) (GameState.objects gs)}
  pure (pid, Asked.MkAsked [] world (Prompt.DeclareAttackers decider pid candidates))

-- Seat 1's declaration of attackers, offering its one Grizzly Bears, seat 2
-- controlling an untapped Grizzly Bears and Forest and holding a Blossoming
-- Defense and a Forest, with two more of each and a Grizzly Bears in its
-- library: CR 400.2 hides which two it holds.
intoOpenMana :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState [ObjectId.ObjectId])
intoOpenMana s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.settled "attacker" "Grizzly Bears", S.cardSetup "Forest"]) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob [S.settled "blocker" "Grizzly Bears", S.cardSetup "Forest"]) {Seat.hand = Seq.fromList (cards ["Blossoming Defense", "Forest"]), Seat.library = Seq.fromList (cards ["Forest", "Blossoming Defense", "Forest", "Grizzly Bears", "Blossoming Defense"])}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)
  attacker <- maybe (Spec.assertFailure s "no attacker") pure (Map.lookup (Label.MkLabel (Text.pack "attacker")) (Staged.objects built))
  pure (Asked.MkAsked [] (Staged.state built) (Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.alice [attacker]))

-- Alice's declaration of attackers at 3 life, offering her one Centaur
-- Courser, Bob at 20 life with a tapped Hill Giant.
swingBack :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState [ObjectId.ObjectId])
swingBack s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.settled "attacker" "Centaur Courser"]) {Seat.life = 3, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob [S.settled "giant" "Hill Giant"]) {Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)
  let named name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
      gs = Staged.state built
  attacker <- named "attacker"
  giant <- named "giant"
  pure (Asked.MkAsked [] gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) giant (GameState.objects gs)} (Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.alice [attacker]))

-- Alice's declaration of attackers with two Grizzly Bears, Bob at 2 life
-- with three: the game as built.
twoIntoThree :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
twoIntoThree s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      bears name = fmap (\i -> S.settled (name <> show i) "Grizzly Bears") [1 :: Int .. 3]
      alice = (S.battlefield S.alice (take 2 (bears "attacker"))) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob (bears "blocker")) {Seat.life = 2, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)

-- Bob's declaration of blockers at this life, Alice attacking with all her
-- creatures, his creatures untapped beside these lands and this hand.
facingBlocks :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Integer -> [String] -> [String] -> [String] -> [String] -> m (GameState.GameState, Decider.Decider, PlayerId.PlayerId, [(ObjectId.ObjectId, [ObjectId.ObjectId])], [ObjectId.ObjectId])
facingBlocks s registry life attacking blocking lands hand = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      settled side = zipWith (\i name -> S.settled (side <> show i) name) [1 :: Int ..]
      library = Seq.fromList (cards (replicate 5 "Forest"))
      alice = (S.battlefield S.alice (settled "attacker" attacking)) {Seat.library = library}
      bob = (S.battlefield S.bob (settled "blocker" blocking <> cards lands)) {Seat.life = life, Seat.hand = Seq.fromList (cards hand), Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)
  maybe (Spec.assertFailure s "no declaration of blockers") pure (untilBlocks (State.runStateT Engine.resumeTurnBasedAction gs))

-- The first declaration of blockers a program asks, every creature offered
-- attacking and every other prompt answered by its default.
untilBlocks :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe (GameState.GameState, Decider.Decider, PlayerId.PlayerId, [(ObjectId.ObjectId, [ObjectId.ObjectId])], [ObjectId.ObjectId])
untilBlocks program = case program of
  Program.Then asked k -> case Asked.prompt asked of
    Prompt.DeclareBlockers decider pid blockers attackers -> Just (Asked.game asked, decider, pid, blockers, attackers)
    Prompt.DeclareAttackers _ _ offered -> untilBlocks (k offered)
    prompt -> untilBlocks (k (Replay.defaultAnswer prompt))
  Program.Return _ -> Nothing

-- Alice in her precombat main phase with an untapped Mountain and a Shock
-- in hand; Bob at 2 life with this many Grizzly Bears, his hand empty: the
-- game as built.
shockAtTwo :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
shockAtTwo s registry bears = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.cardSetup "Mountain"]) {Seat.hand = Seq.fromList (cards ["Shock"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob (fmap (\n -> S.settled ("his" <> show n) "Grizzly Bears") [1 .. bears])) {Seat.life = 2, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)

-- Alice's board for Shock beside Rockslide Sorcerer: a Mountain and the
-- Sorcerer, Shock in hand, Bob at 3 life with no permanents.
shockBesideSorcerer :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
shockBesideSorcerer s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.cardSetup "Mountain", S.settled "sorcerer" "Rockslide Sorcerer"]) {Seat.hand = Seq.fromList (cards ["Shock"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob []) {Seat.life = 3, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)

-- Alice's board for Abrade: two Mountains and Abrade in hand, Bob's
-- Grizzly Bears and Ornithopter, and the Bears' id.
abradeAtBears :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, ObjectId.ObjectId)
abradeAtBears s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards ["Mountain", "Mountain"])) {Seat.hand = Seq.fromList (cards ["Abrade"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob [S.settled "bears" "Grizzly Bears", S.settled "thopter" "Ornithopter"]) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  bears <- maybe (Spec.assertFailure s "no Grizzly Bears") pure (Map.lookup (Label.MkLabel (Text.pack "bears")) (Staged.objects built))
  pure (Staged.state built, bears)

-- Alice's board for Forked Bolt: a Mountain and Forked Bolt in hand, Bob at
-- 2 life with Grizzly Bears.
forkedBoltAtTwo :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
forkedBoltAtTwo s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice [S.cardSetup "Mountain"]) {Seat.hand = Seq.fromList (cards ["Forked Bolt"]), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears"]) {Seat.life = 2, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)

-- Alice's board for casting a spell: `lands` on the battlefield and `hand`
-- in hand, Bob at `life` with `his` permanents, Alice holding priority.
castingAtLife :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> [String] -> Integer -> m GameState.GameState
castingAtLife s registry hand lands his life = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards lands)) {Seat.hand = Seq.fromList (cards hand), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob (fmap (\(n, name) -> S.settled ("his" <> show n) name) (zip [1 :: Int ..] his))) {Seat.life = life, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  pure gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}

-- Alice's board for Volunteer Militia: a Plains, an Island and a Forest
-- and the Militia in hand, Bob with no permanents, Alice holding priority.
militiaOnThreeLands :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
militiaOnThreeLands s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards ["Plains", "Island", "Forest"])) {Seat.hand = Seq.fromList (cards ["Volunteer Militia"]), Seat.library = Seq.fromList (cards (replicate 5 "Plains"))}
      bob = (S.battlefield S.bob []) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  pure gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}

-- Alice's priority decision in her end step, `permanents` untapped and her
-- hand empty, Bob with no permanents, an activation offered: activating
-- changes nothing a playout scores.
atEndWith :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
atEndWith s registry permanents = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards permanents)) {Seat.library = Seq.fromList (cards (replicate 5 "Swamp"))}
      bob = (S.battlefield S.bob []) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice (Phase.Ending EndingStep.EndStep))
  let gs = built {GameState.turn = (GameState.turn built) {TurnRegisters.priority = Just S.alice}}
      first :: (Stack.HasCallStack) => Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      first program = case program of
        Program.Then asked k
          | Prompt.Concede _ <- Asked.prompt asked -> first (k Concession.Continues)
          | Prompt.ChooseAction decider pid menu <- Asked.prompt asked,
            pid == S.alice,
            Foldable.any (\action -> case action of Action.Activate {} -> True; _ -> False) menu ->
              pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
        _ -> Spec.assertFailure s "Alice is asked to act, an activation offered"
  first (State.runStateT Engine.resumePriority gs)

-- Alice's priority decision in Bob's draw step, this permanent and these
-- others hers and these creatures his, all untapped.
besideAttackers :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
besideAttackers s registry permanent others creatures = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))
      alice = (S.battlefield S.alice (S.settled "hers" permanent : fmap S.cardSetup others)) {Seat.library = library}
      bob = (S.battlefield S.bob (zipWith (\i name -> S.settled ("his" <> show i) name) [1 :: Int ..] creatures)) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.bob (Phase.Beginning BeginningStep.DrawStep))
  alicesPriority s gs

-- Alice's priority decision in this step of her own turn, these cards in her
-- hand and these permanents hers, untapped and settled, Bob with a Grizzly
-- Bears.
beginning :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> BeginningStep.BeginningStep -> [String] -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
beginning s registry step hand permanents = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))
      alice = (S.battlefield S.alice (zipWith (\i name -> S.settled ("hers" <> show i) name) [1 :: Int ..] permanents)) {Seat.hand = Seq.fromList (fmap S.cardSetup hand), Seat.library = library}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears"]) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice (Phase.Beginning step))
  alicesPriority s gs

-- Alice's priority decision in this phase of `active`'s turn, this card in her
-- hand beside the lands to cast it, these creatures hers and these Bob's,
-- settled, the game changed first by their ids.
pumping :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> PlayerId.PlayerId -> Phase.Phase -> [String] -> [String] -> ([ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState) -> m (Asked.Asked GameState.GameState Action.Action)
pumping s registry card active phase hers his change = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))
      creatures side = zipWith (\i name -> S.settled (side <> show i) name) [1 :: Int ..]
      alice = (S.battlefield S.alice (creatures "hers" hers <> fmap S.cardSetup ["Plains", "Plains", "Forest", "Mountain"])) {Seat.hand = Seq.singleton (S.cardSetup card), Seat.library = library}
      bob = (S.battlefield S.bob (creatures "his" his)) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) active phase)
  alicesPriority s (change (creaturesOf S.alice gs) (creaturesOf S.bob gs) gs)

-- The creatures a player controls.
creaturesOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
creaturesOf pid gs = filter (\oid -> Projection.View.controllerOf oid gs == Just pid && Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (Set.toList (GameState.battlefield gs))

-- These creatures attacking that player, each blocked by these.
fighting :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
fighting defender attackers blockers gs =
  let turn = GameState.turn gs
      combat = (TurnRegisters.combat turn) {Combat.attackers = Map.fromList (fmap (\oid -> (oid, AttackTarget.OfPlayer defender)) attackers), Combat.blockers = Map.fromList (fmap (\oid -> (oid, Set.fromList blockers)) attackers)}
   in gs {GameState.turn = turn {TurnRegisters.combat = combat}}

-- Alice at this life total.
withLife :: Integer -> GameState.GameState -> GameState.GameState
withLife life gs = gs {GameState.players = Map.adjust (\player -> player {Player.life = life}) S.alice (GameState.players gs)}

-- Each card in Alice's hand cast face up, under its front face's name.
castsInHand :: GameState.GameState -> [Action.Action]
castsInHand gs = do
  oid <- foldMap Foldable.toList (Map.lookup S.alice (GameState.hand gs))
  face <- Foldable.toList (Engine.Game.faceOf oid gs)
  pure (Action.Cast oid (Face.name face) Facing.FaceUp)

-- The search bot's budget unless told otherwise, by `method`, with finals.
convinced :: SearchMethod.SearchMethod -> SearchBudget.SearchBudget
convinced method = PlayOptions.budget {SearchBudget.finals = 2, SearchBudget.method = method}

-- The rest of the turn played on from `gs`'s priority decision
-- (Engine.resumePriority), every seat the tactical policy, in 24 seeds: what
-- `found` takes of each answer, in order.
tactically :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> (forall r. GameState.GameState -> Prompt.Prompt r -> r -> Maybe x) -> m [[x]]
tactically s gs found =
  let turn = TurnRegisters.turnNumber (GameState.turn gs)
      policy :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
      policy = Search.tactical (S.fixtureRegistry [])
      go :: Int -> [x] -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play m [x]
      go left taken program = case program of
        Program.Then asked k
          | left > 0,
            TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) == turn -> do
              answer <- Answerer.unwrap policy asked
              go (left - 1) (Foldable.toList (found (Asked.game asked) (Asked.prompt asked) answer) <> taken) (k answer)
        _ -> pure (reverse taken)
   in traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (go (200 :: Int) [] (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) [1 .. 24]

-- Alice's priority decision in her precombat main phase with Flowstone
-- Shambler, whose pump lowers its toughness and so is not 'Search.premature',
-- an untapped Mountain and a Grizzly Bears, Bob with two Grizzly Bears.
flowstoneShambler :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState Action.Action)
flowstoneShambler s registry = do
  let alice = (S.battlefield S.alice [S.cardSetup "Mountain", S.settled "shambler" "Flowstone Shambler", S.settled "bears" "Grizzly Bears"]) {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Mountain"))}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears", S.settled "other" "Grizzly Bears"]) {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  alicesPriority s gs

-- 'holding' in her postcombat main phase, the last chance this turn to cast
-- it, two of `land` untapped.
holdingAfterCombat :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> m (Asked.Asked GameState.GameState Action.Action)
holdingAfterCombat s registry card land = holding s registry card (replicate 2 land) land Phase.PostcombatMain

-- Alice's priority decision in `phase` of her turn, `lands` untapped and
-- `card` alone in hand, Bob with one of `land`, which fills both libraries.
holding :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> String -> Phase.Phase -> m (Asked.Asked GameState.GameState Action.Action)
holding s registry card lands land phase = do
  let library = Seq.fromList (replicate 5 (S.cardSetup land))
      alice = (S.battlefield S.alice (fmap S.cardSetup lands)) {Seat.hand = Seq.singleton (S.cardSetup card), Seat.library = library}
      bob = (S.battlefield S.bob [S.cardSetup land]) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice phase)
  alicesPriority s gs

-- Alice's priority decision in her postcombat main phase at 17 life, a Salt
-- Road Patrol and two Plains untapped, her Sungrace Pegasus and Abzan Battle
-- Priest tapped and her hand empty, Bob with these creatures.
outlasting :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
outlasting s registry creatures = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Plains"))
      settled name = S.settled name name
      alice = (S.battlefield S.alice (fmap settled ["Salt Road Patrol", "Sungrace Pegasus", "Abzan Battle Priest"] <> replicate 2 (S.cardSetup "Plains"))) {Seat.life = 17, Seat.library = library}
      bob = (S.battlefield S.bob (fmap settled creatures)) {Seat.library = library}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice Phase.PostcombatMain)
  let gs = Staged.state built
      attacked = Maybe.mapMaybe (\name -> Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built)) ["Sungrace Pegasus", "Abzan Battle Priest"]
  alicesPriority s gs {GameState.objects = Foldable.foldl' (flip (Map.adjust (\o -> o {Object.tapped = TapState.Tapped}))) (GameState.objects gs) attacked}

-- Alice's priority decision on this board, hers to make first.
alicesPriority :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> m (Asked.Asked GameState.GameState Action.Action)
alicesPriority s gs = do
  let first :: (Stack.HasCallStack) => Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      first program = case program of
        Program.Then asked k
          | Prompt.Concede _ <- Asked.prompt asked -> first (k Concession.Continues)
          | Prompt.ChooseAction decider pid menu <- Asked.prompt asked, pid == S.alice -> pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
        _ -> Spec.assertFailure s "Alice is asked to act"
  first (State.runStateT Engine.resumePriority gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}})

-- Alice's board for Hero's Resolve: two Plains and a Grizzly Bears, Bob with
-- a Grizzly Bears, and the id of hers.
resolveAtBears :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, ObjectId.ObjectId)
resolveAtBears s registry = do
  let alice = (S.battlefield S.alice [S.cardSetup "Plains", S.cardSetup "Plains", S.settled "bears" "Grizzly Bears"]) {Seat.hand = Seq.singleton (S.cardSetup "Hero's Resolve"), Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Plains"))}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears"]) {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  bears <- maybe (Spec.assertFailure s "no Grizzly Bears") pure (Map.lookup (Label.MkLabel (Text.pack "bears")) (Staged.objects built))
  let gs = Staged.state built
  pure (gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}, bears)

-- Alice's first cast at her priority decision, her announcement of that many
-- targets for each slot, and the choice of targets it leads to.
targetsAsked :: Natural.Type.Natural -> GameState.GameState -> Maybe (Action.Action, [Search.Step], Asked.Asked GameState.GameState Search.Targets)
targetsAsked count gs =
  let go :: Maybe Action.Action -> [Search.Step] -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Action.Action, [Search.Step], Asked.Asked GameState.GameState Search.Targets)
      go taken steps program = case program of
        Program.Then asked k -> case Asked.prompt asked of
          Prompt.Concede _ -> go taken steps (k Concession.Continues)
          Prompt.ChooseAction _ _ menu | action : _ <- filter isCast menu -> go (Just action) steps (k action)
          Prompt.AnnounceTargets _ _ _ offers -> let counts = count <$ offers in go taken (steps <> [Search.Announced counts]) (k counts)
          Prompt.ChooseTargets decider chooser oid offered -> fmap (\action -> (action, steps, Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseTargets decider chooser oid offered))) taken
          _ -> Nothing
        Program.Return _ -> Nothing
   in go Nothing [] (State.runStateT Engine.resumePriority gs)

-- Whether an action activates an ability (CR 602.2).
isActivation :: Action.Action -> Bool
isActivation action = case action of
  Action.Activate {} -> True
  _ -> False

-- How many abilities are activated in the rest of the turn, every seat
-- answering as that playout policy does.
activationsIn :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Playout.Playout -> GameState.GameState -> Word.Word32 -> m Int
activationsIn s playout gs seed =
  let registry :: Registry.Registry m
      registry = S.fixtureRegistry []
      policy = Search.policyOf registry PlayOptions.budget {SearchBudget.playout = playout}
      seats = Game.consulting registry (Map.fromList [(S.alice, policy), (S.bob, policy)])
      turn = TurnRegisters.turnNumber . GameState.turn
      go :: Int -> Int -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play m Int
      go left most program = case program of
        Program.Then asked k
          | left > 0 && turn (Asked.game asked) == turn gs -> Answerer.unwrap seats asked >>= go (left - 1) (max most (Seq.length (TurnRegisters.activationsThisTurn (GameState.turn (Asked.game asked))))) . k
        _ -> pure most
   in either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (go 200 0 (State.runStateT Engine.resumePriority gs)) (S.seeded seed))

-- Alice's next priority decision, once she takes the first activation offered
-- with any X at 0.
activatedForNothing :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Asked.Asked GameState.GameState Action.Action -> m (Asked.Asked GameState.GameState Action.Action)
activatedForNothing s from =
  let go :: (Stack.HasCallStack) => Bool -> Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      go acted program = case program of
        Program.Then asked k -> case Asked.prompt asked of
          Prompt.Concede _ -> go acted (k Concession.Continues)
          Prompt.ChooseX {} -> go acted (k (XDecision.Announces 0))
          Prompt.ChooseAction decider pid menu
            | acted -> pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
            | action : _ <- filter isActivation menu -> go True (k action)
          _ -> Spec.assertFailure s "Alice activates an ability and is asked to act again"
        Program.Return _ -> Spec.assertFailure s "the game goes on"
   in go False (State.runStateT Engine.resumePriority (Asked.game from))

-- Alice's priority decision with her own Boomerang on the stack, aimed at
-- Bob's Grizzly Bears, Counterspell in hand and two Islands untapped: the
-- one cast offered counters her own spell.
ownSpellOnStack :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState Action.Action)
ownSpellOnStack s registry = do
  gs <- castingAtLife s registry ["Boomerang", "Counterspell"] (replicate 4 "Island") ["Grizzly Bears"] 20
  let named name g oid = Set.member (CardName.MkCardName (Text.pack name)) (ProjectedCharacteristics.names (Projection.project oid g))
      go :: (Stack.HasCallStack) => Int -> Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      go left program = case program of
        Program.Then asked k
          | left <= 0 -> Spec.assertFailure s "Alice is never asked to act with Boomerang on the stack"
          | otherwise -> case Asked.prompt asked of
              Prompt.Concede _ -> go (left - 1) (k Concession.Continues)
              Prompt.ChooseAction decider pid menu
                | pid == S.alice,
                  Foldable.any (named "Boomerang" (Asked.game asked)) (TurnRegisters.stack (GameState.turn (Asked.game asked))),
                  Foldable.any isCast menu ->
                    pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
                | pid == S.alice,
                  cast : _ <-
                    ( do
                        action@(Action.Cast oid _ _) <- menu
                        Monad.guard (named "Boomerang" (Asked.game asked) oid)
                        pure action
                    ) ->
                    go (left - 1) (k cast)
              Prompt.ChooseTargets _ _ _ slots ->
                let bobs = Set.filter (maybe False (\oid -> Projection.View.controllerOf oid (Asked.game asked) == Just S.bob) . Recipient.objectOf)
                 in go (left - 1) (k (fmap (\(count, legal) -> Set.fromList (List.genericTake count (Set.toList (bobs legal)))) slots))
              prompt -> go (left - 1) (k (Replay.defaultAnswer prompt))
        _ -> Spec.assertFailure s "the game ended before Alice was asked to act"
  go 100 (State.runStateT Engine.resumePriority gs)

-- Force Spike's CR 118.12a offer to Alice: her Grizzly Bears cast with three
-- Forests, Bob's Force Spike cast at it with an Island.
forceSpiked :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState PaymentDecision.PaymentDecision)
forceSpiked s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards (replicate 3 "Forest"))) {Seat.hand = Seq.fromList (cards ["Grizzly Bears"]), Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob (cards ["Island"])) {Seat.hand = Seq.fromList (cards ["Force Spike"]), Seat.library = Seq.fromList (cards (replicate 5 "Island"))}
  built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  let gs = built {GameState.turn = (GameState.turn built) {TurnRegisters.priority = Just S.alice}}
      named name g oid = Set.member (CardName.MkCardName (Text.pack name)) (ProjectedCharacteristics.names (Projection.project oid g))
      casting name g menu = do
        action@(Action.Cast oid _ _) <- menu
        Monad.guard (named name g oid)
        pure action
      go :: (Stack.HasCallStack) => Int -> Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState PaymentDecision.PaymentDecision)
      go left program = case program of
        Program.Then asked k
          | left <= 0 -> Spec.assertFailure s "Alice is never offered Force Spike's payment"
          | otherwise -> case Asked.prompt asked of
              prompt@(Prompt.ChooseToPay _ payer _ PayOffer.AtClause {} _ _) | payer == S.alice -> pure (Asked.MkAsked [] (Asked.game asked) prompt)
              Prompt.ChooseAction _ pid menu
                | pid == S.alice, cast : _ <- casting "Grizzly Bears" (Asked.game asked) menu -> go (left - 1) (k cast)
                | pid == S.bob, cast : _ <- casting "Force Spike" (Asked.game asked) menu -> go (left - 1) (k cast)
              prompt -> go (left - 1) (k (Replay.defaultAnswer prompt))
        _ -> Spec.assertFailure s "the game ended before Alice was offered Force Spike's payment"
  go 100 (State.runStateT Engine.resumePriority gs)

-- The rest of Alice's turn played on from `gs`'s priority decision
-- (Engine.resumePriority), Alice the search bot at `budget`, Bob the random
-- bot, from `seed`: whether a permanent named `card` is on the battlefield at
-- the first prompt of the next turn, and the most of Alice's lands tapped at
-- any prompt through it; Nothing past 400 prompts.
alicesTurn :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> String -> SearchBudget.SearchBudget -> GameState.GameState -> Word.Word32 -> m (Maybe (Bool, Int))
alicesTurn s card budget gs seed =
  let registry :: Registry.Registry (State.StateT Search.Kept m)
      registry = Registry.hoist Trans.lift (S.fixtureRegistry [])
      seats = Game.consulting registry (Map.fromList [(S.alice, Search.search registry budget Weights.neutral Search.known (pure []) (pure Search.blank) (Search.MkAim (Game.underneath State.get) (Game.underneath . State.put)) (pure ()) Search.unhurried), (S.bob, Game.bot registry)])
      tapped g =
        Foldable.length
          (filter (\oid -> (Projection.View.controllerOf oid g == Just S.alice) && Set.member CardType.Land (ProjectedCharacteristics.cardTypes (Projection.project oid g)) && (fmap Object.tapped (Engine.Game.lookupObject oid g) == Just TapState.Tapped)) (Set.toList (GameState.battlefield g)))
      landed g = Foldable.any (Set.member (CardName.MkCardName (Text.pack card)) . ProjectedCharacteristics.names . (\x -> Projection.project x g)) (Set.toList (GameState.battlefield g))
      go :: Int -> Int -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play (State.StateT Search.Kept m) (Maybe (Bool, Int))
      go left most program = case program of
        Program.Then asked k
          | TurnRegisters.activePlayer (GameState.turn (Asked.game asked)) /= S.alice -> pure (Just (landed (Asked.game asked), max most (tapped (Asked.game asked))))
          | left > 0 -> Answerer.unwrap seats asked >>= go (left - 1) (max most (tapped (Asked.game asked))) . k
        _ -> pure Nothing
   in either (Spec.assertFailure s . Text.unpack) pure =<< State.evalStateT (Except.runExceptT (State.evalStateT (go (400 :: Int) 0 (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) Search.nothingKept

-- Whether Alice's first cast or activation offered is on the stack once paid for,
-- as the search bot's seat pays or, else, as a playout does.
castPaid :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Bool -> GameState.GameState -> Word.Word32 -> m Bool
castPaid s seated gs seed =
  let registry :: Registry.Registry (State.StateT Search.Kept m)
      registry = Registry.hoist Trans.lift (S.fixtureRegistry [])
      seat = Search.search registry PlayOptions.budget Weights.neutral Search.known (pure []) (pure Search.blank) (Search.MkAim (Game.underneath State.get) (Game.underneath . State.put)) (pure ()) Search.unhurried
      policy = Game.consulting registry (Map.fromList [(S.alice, Search.policyOf registry PlayOptions.budget)])
      go :: Bool -> Search.Script -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play (State.StateT Search.Kept m) Bool
      go acted script program = case program of
        Program.Then asked k -> case Asked.prompt asked of
          Prompt.Concede _ -> go acted script (k Concession.Continues)
          Prompt.ChooseAction _ _ menu
            | acted -> pure (not (Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked)))))
            | action : _ <- filter (\action -> isCast action || isActivation action) menu -> go True script (k action)
          _
            | seated -> Answerer.unwrap seat asked >>= go acted script . k
            | otherwise -> Search.answering policy script asked >>= \(answer, rest) -> go acted rest (k answer)
        Program.Return _ -> pure False
   in either (Spec.assertFailure s . Text.unpack) pure =<< State.evalStateT (Except.runExceptT (State.evalStateT (go False (Search.scripted []) (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) Search.nothingKept

-- Every step of every line Search.aimed searches beside Alice's first cast
-- offered at the priority decision restarted in `gs`.
castLines :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> m [Search.Step]
castLines s gs =
  let first :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe [Search.Step]
      first program = case program of
        Program.Then asked k
          | Prompt.Concede _ <- Asked.prompt asked -> first (k Concession.Continues)
          | Prompt.ChooseAction _ pid menu <- Asked.prompt asked,
            pid == S.alice,
            action : _ <- filter isCast menu ->
              Just (foldMap (foldMap NonEmpty.toList . snd) (Search.aimed S.alice (Asked.game asked) action))
        _ -> Nothing
   in maybe (Spec.assertFailure s "Alice is asked to act, a cast offered") pure (first (State.runStateT Engine.resumePriority gs))

-- Every recipient a line's targets name.
recipientsOf :: [Search.Step] -> Set.Set Recipient.Recipient
recipientsOf = foldMap (\step -> case step of Search.Targeted targets -> Set.unions (Map.elems targets); _ -> Set.empty)

-- A line's modes chosen, numbers of targets announced, and recipients.
answersOf :: [Search.Step] -> ([Seq.Seq ModeIndex.ModeIndex], [Natural.Type.Natural], Set.Set Recipient.Recipient)
answersOf line =
  ( do
      Search.Moded modes <- line
      pure modes,
    do
      Search.Announced counts <- line
      Map.elems counts,
    recipientsOf line
  )

-- Alice's answers to her modes, costs, optional additional costs, splices,
-- values of X, announced numbers of targets and first `aims` choices of targets in the
-- game played on from `gs`'s priority decision (Engine.resumePriority),
-- through the last of those, Alice the search bot at `budget` keeping the line
-- it chose, Bob the random bot, from `seed`; Nothing if that many choices of
-- targets of hers are not asked within 200 prompts.
linedIn :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Natural.Type.Natural -> SearchBudget.SearchBudget -> GameState.GameState -> Word.Word32 -> m (Maybe [Search.Step])
linedIn s aims budget gs seed =
  let lifted :: Registry.Registry (State.StateT Search.Kept m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      searcher = Search.search lifted budget Weights.neutral Search.known (pure []) (pure Search.blank) (Search.MkAim (Game.underneath State.get) (Game.underneath . State.put)) (pure ()) Search.unhurried
      seats = Game.consulting lifted (Map.fromList [(S.alice, searcher), (S.bob, Game.bot lifted)])
      go :: Int -> Natural.Type.Natural -> [Search.Step] -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play (State.StateT Search.Kept m) (Maybe [Search.Step])
      go left more taken program = case program of
        Program.Then asked k
          | left > 0 -> case Asked.prompt asked of
              Prompt.ChooseTargets _ chooser _ _
                | chooser == S.alice ->
                    Answerer.unwrap seats asked >>= \targets ->
                      if more <= 1 then pure (Just (reverse (Search.Targeted targets : taken))) else go (left - 1) (more - 1) (Search.Targeted targets : taken) (k targets)
              Prompt.ChooseModes _ chooser _ _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \modes -> go (left - 1) more (Search.Moded modes : taken) (k modes)
              Prompt.AnnounceTargets _ chooser _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \counts -> go (left - 1) more (Search.Announced counts : taken) (k counts)
              Prompt.ChooseCost _ chooser _ _ _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \candidate -> go (left - 1) more (Search.Costed candidate : taken) (k candidate)
              Prompt.ChooseKicker _ chooser _ keyword which _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \times -> go (left - 1) more (Search.Kicked keyword which times : taken) (k times)
              Prompt.ChooseSplice _ chooser _ _ | chooser == S.alice -> Answerer.unwrap seats asked >>= \cards -> go (left - 1) more (Search.Spliced cards : taken) (k cards)
              Prompt.ChooseX _ chooser _ slot _ _
                | chooser == S.alice ->
                    Answerer.unwrap seats asked >>= \value ->
                      go
                        (left - 1)
                        more
                        ( ( do
                              XDecision.Announces n <- [value]
                              pure (Search.Valued slot n)
                          )
                            <> taken
                        )
                        (k value)
              _ -> Answerer.unwrap seats asked >>= go (left - 1) more taken . k
        _ -> pure Nothing
   in either (Spec.assertFailure s . Text.unpack) pure =<< State.evalStateT (Except.runExceptT (State.evalStateT (go (200 :: Int) aims [] (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) Search.nothingKept

-- The search bot's answer at `budget` and `weights`, from `seed`.
searchedAt :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> SearchBudget.SearchBudget -> Weights.Weights -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedAt s budget weights asked seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget weights Search.known (pure []) (pure Search.blank) Search.unkept (pure ()) Search.unhurried) asked) (S.seeded seed))

-- The search bot's answer, at a budget of 2 samples cut off after 40 prompts,
-- the neutral weights, from `seed`.
searched :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searched s = searchedMaking s 0

-- 'searched', making a mistake at this percent of its decisions.
searchedMaking :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Natural.Type.Natural -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedMaking s mistakes asked seed =
  let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 40, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = mistakes, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
   in either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget Weights.neutral Search.known (pure []) (pure Search.blank) Search.unkept (pure ()) Search.unhurried) asked) (S.seeded seed))

-- Whether an action plays a land.
isPlay :: Action.Action -> Bool
isPlay action = case action of
  Action.Play {} -> True
  _ -> False

-- Whether an action casts a card with no permanent type (CR 110.4).
notPermanent :: GameState.GameState -> Action.Action -> Bool
notPermanent gs action = case action of
  Action.Cast oid _ _ -> not (Foldable.any Card.isPermanentType (ProjectedCharacteristics.cardTypes (Projection.project oid gs)))
  _ -> False

-- Whether an action casts a spell.
isCast :: Action.Action -> Bool
isCast action = case action of
  Action.Cast {} -> True
  _ -> False

-- No feature weighted.
zero :: Features.Features
zero = Features.MkFeatures 0 0 0 0 0 0 0

-- The game with every player but `pid` at 1 life.
othersAtOneLife :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
othersAtOneLife pid gs = gs {GameState.players = Map.mapWithKey (\p player -> if p == pid then player else player {Player.life = 1}) (GameState.players gs)}

-- The game with `pid` at 1 life.
atOneLife :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
atOneLife pid gs = gs {GameState.players = Map.adjust (\player -> player {Player.life = 1}) pid (GameState.players gs)}

-- The declarer and the creatures of the first combat declaration a program
-- asks; Nothing if it asks anything else first.
declaresAgain :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Either (PlayerId.PlayerId, [ObjectId.ObjectId]) (PlayerId.PlayerId, [(ObjectId.ObjectId, [ObjectId.ObjectId])], [ObjectId.ObjectId]))
declaresAgain program = case program of
  Program.Then asked _ -> case Asked.prompt asked of
    Prompt.DeclareAttackers _ pid candidates -> Just (Left (pid, candidates))
    Prompt.DeclareBlockers _ pid blockers attackers -> Just (Right (pid, blockers, attackers))
    _ -> Nothing
  Program.Return _ -> Nothing

-- The step and the menu of the first priority decision a program asks of seat
-- 1, once it has not conceded; Nothing if it asks anything else first.
asksAgain :: Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Phase.Phase, [Action.Action])
asksAgain program = case program of
  Program.Then asked k -> case Asked.prompt asked of
    Prompt.Concede _ -> asksAgain (k Concession.Continues)
    Prompt.ChooseAction _ pid menu | pid == S.alice -> Just (TurnRegisters.phase (GameState.turn (Asked.game asked)), menu)
    _ -> Nothing
  Program.Return _ -> Nothing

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
                traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Search.sample prior Search.blank viewer gs) (S.seeded n))) [1 .. 8 :: Word.Word32]
              theirs world = printingsOf world (Search.unseen Search.blank viewer gs S.bob)
          casual <- dealtBy PlayOptions.none Nothing
          Foldable.for_ casual $ \world -> do
            Spec.assertEqWith s "the viewer's view" (PlayerView.viewFor (Viewpoint.Seat viewer) world) (PlayerView.viewFor (Viewpoint.Seat viewer) gs)
            Spec.assertEqWith s "the viewer's own unseen cards, as a whole" (List.sort (sources world (Search.unseen Search.blank viewer gs viewer))) (List.sort (sources gs (Search.unseen Search.blank viewer gs viewer)))
          Spec.assertEqWith s "the opponent's unseen cards, no format, from every card" (Set.fromList (foldMap theirs casual)) (Set.fromList [courser, shahrazad])
          underVintage <- dealtBy PlayOptions.none (Just vintage)
          Spec.assertEqWith s "the opponent's unseen cards, under vintage, which bans Shahrazad" (Set.fromList (foldMap theirs underVintage)) (Set.singleton courser)
          oldSchool <- dealtBy PlayOptions.none {PlayOptions.pool = Just (Text.pack "oldschool")} (Just vintage)
          Spec.assertEqWith s "the opponent's unseen cards, old school's pool named, which lacks Centaur Courser" (Set.fromList (foldMap theirs oldSchool)) (Set.singleton shahrazad)

        Spec.it s "CR 108.2a a pool holds no card a library cannot, nontraditional, an Attraction, a Contraption or a conspiracy, and no synthetic card" $ do
          cards <- traverse (fmap Printing.card . S.printingOf s registry) ["Centaur Courser", "Agyrem", "Bumper Cars", "Arms Depot", "Backup Plan", "Synthetic Ability Audit"]
          found <- Command.poolOf (pure (Left (Text.pack "no pool, so no table"))) Nothing (fmap Right cards)
          Spec.assertEqWith s "the pool" (fmap (fmap (Face.name . Card.combined . Printing.card) . Maybe.catMaybes . Foldable.toList) found) (Right [CardName.MkCardName (Text.pack "Centaur Courser")])

-- Seat 1's first priority decision with a choice from turn 3 on, in
-- 'capturing''s game, at which seat 2 shows cards `shown` takes.
showing :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> (Map.Map Printing.Printing Natural.Type.Natural -> Bool) -> m GameState.GameState
showing s registry shown =
  let found :: Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, ())
      found asked = case Asked.prompt asked of
        Prompt.ChooseAction decider pid menu
          | pid == S.alice && Search.searchable asked decider pid (Search.options pid (Asked.game asked) menu) && shown (Search.seen Search.blank S.alice (Asked.game asked) S.bob) -> Just (Asked.game asked, ())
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
