-- Pattern matching on Parun.Types.Prompt, a GADT, in an answerer below.
{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.PlayerView: what a view of a game shows, a seat's or one
-- of no seat's (Parun.Types.Viewpoint), and that nothing it may not see reaches
-- the encoded view.
module Parun.PlayerViewSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.BotSpec as BotSpec
import qualified Parun.CardSpec as CardSpec
import qualified Parun.Cards as Cards
import qualified Parun.Codec.PlayerView as Codec.PlayerView
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Combat as Engine.Combat
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Driver as Driver
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counterspell as Event
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Monarch as Monarch
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Engine.Stack
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Bot as Bot
import qualified Parun.Play.Chance as Chance
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.AffectedBy as AffectedBy
import qualified Parun.Types.Answer as Answer
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AwaitedEvent as AwaitedEvent
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Board as Board
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Casting as Casting
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExileLooker as ExileLooker
import qualified Parun.Types.ExiledCopy as ExiledCopy
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.Links as Links
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Move as Move
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectLink as ObjectLink
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Pairing as Pairing
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerView as PlayerView.Type
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Reply as Reply
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RollWatch as RollWatch
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Taking as Taking
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.When as When
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Board as Web.Board
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Yields as Yields

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "PlayerView" $ do
  Spec.it s "CR 726.1 / 727.1 / 732.1 / 702.26b every seat sees the game's designations, phased-out permanents and its designations" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (phased, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (bearer, g2) = S.addPermanent piker S.alice g1
        gs =
          g2
            { GameState.crowns = Map.singleton Crown.Monarch S.alice,
              GameState.initiative = Just S.bob,
              GameState.daytime = Just Daytime.Day,
              GameState.battlefield = Set.delete phased (GameState.battlefield g2),
              GameState.phasedOut = Map.singleton phased (PhasedOut.Directly S.alice),
              GameState.objects = Map.adjust (\o -> o {Object.ringBearerFor = Just S.alice, Object.designations = Set.singleton Designation.Renowned}) bearer (GameState.objects g2),
              GameState.players = Map.adjust (\p -> p {Player.ringTemptations = 2, Player.speed = Just 3, Player.coolness = 40}) S.alice (GameState.players g2)
            }
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
    Spec.assertEqWith s "designations" (Map.lookup Crown.Monarch (PlayerView.Type.crowns view), PlayerView.Type.initiative view, PlayerView.Type.daytime view) (Just S.alice, Just S.bob, Just Daytime.Day)
    Spec.assertEqWith s "phased out" (fmap ObjectView.object (PlayerView.Type.phasedOut view)) [phased]
    Spec.assertEqWith s "the Ring-bearer" (fmap (\o -> (ObjectView.ringBearerFor o, ObjectView.designations o)) (Foldable.find ((== bearer) . ObjectView.object) (PlayerView.Type.battlefield view))) (Just (Just S.alice, Set.singleton Designation.Renowned))
    Spec.assertEqWith s "the seat's" (fmap (\seat -> (SeatView.ringTemptations seat, SeatView.speed seat, SeatView.coolness seat)) (seatOf S.alice view)) (Just (2, Just 3, 40))

  Spec.it s "an opponent's hidden cards reach no part of the encoded view" $ do
    gs <- started s registry
    let rendered = Text.unpack (Common.render (Codec.encode Codec.PlayerView.codec (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)))
        hidden = hiddenOf S.alice gs
        own = Set.unions (fmap (\x -> Projection.namesOf x gs) (Game.zoneMembers Zone.Hand S.bob gs <> Game.zoneMembers Zone.Library S.bob gs))
        theirs = Set.difference (Set.unions (fmap (\x -> Projection.namesOf x gs) hidden)) own
        bobsHand = Set.unions (fmap (\x -> Projection.namesOf x gs) (Game.zoneMembers Zone.Hand S.bob gs))
        named name = List.isInfixOf (Text.unpack (CardName.unwrap name)) rendered
        idOf oid = Foldable.any (\key -> List.isInfixOf ("\"" <> key <> "\":" <> show (ObjectId.unwrap oid) <> ",") rendered) ["object", "card"]
    Spec.assertBool s (not (Set.null theirs)) "alice holds cards bob's deck lacks"
    Spec.assertBool s (not (Foldable.any named (Set.toList theirs))) "no name"
    Spec.assertBool s (not (Foldable.any idOf hidden)) "no id"
    Spec.assertBool s (Foldable.all named (Set.toList bobsHand)) "own hand"
  Spec.it s "CR 400.2 a seat answers from its own view" $ do
    gs <- started s registry
    let prompt = Prompt.ChooseDiscard (Decide.deciderFor S.bob gs) S.bob (Game.zoneMembers Zone.Hand S.bob gs) 1 Seq.empty
        recorder :: Answerer.Answerer (Asked.Asked PlayerView.Type.PlayerView) (State.State [PlayerView.Type.PlayerView])
        recorder = Answerer.MkAnswerer (\question -> State.put [Asked.game question] >> pure (Replay.defaultAnswer (Asked.prompt question)))
        fallback :: Answerer.Answerer (Asked.Asked GameState.GameState) (State.State [PlayerView.Type.PlayerView])
        fallback = Answerer.MkAnswerer (\asked -> State.put [] >> pure (Replay.defaultAnswer (Asked.prompt asked)))
        seen = State.execState (Answerer.unwrap (Driver.seated recorder fallback) (Asked.MkAsked [] gs prompt)) [PlayerView.viewFor (Viewpoint.Seat S.alice) gs]
    Spec.assertBool s (PlayerView.viewFor (Viewpoint.Seat S.alice) gs /= PlayerView.viewFor (Viewpoint.Seat S.bob) gs) "the two views differ"
    Spec.assertEqWith s "bob's view" seen [PlayerView.viewFor (Viewpoint.Seat S.bob) gs]
  -- Non-interference over every question of seeded bot games: each card a
  -- viewpoint may not see becomes another card, and its view does not change.
  Spec.it s "CR 400.2 nothing a seat may not see reaches its view, nor anything not public the public one, at any question of a bot game" $ do
    matchup <- BotSpec.bears s registry
    other <- S.printingOf s registry "Mindslaver"
    let results = fmap (leaks other) (botGame matchup)
    Spec.assertGtWith s "questions checked" (Foldable.length results) 100
    Spec.assertEqWith s "views that moved" (Foldable.concatMap snd results) []
    Spec.assertGtWith s "cards changed" (Foldable.sum (fmap fst results)) 0
  -- An object shows a face to the every-seat view exactly where some seat's own
  -- view shows it, as that view shows it. Two of alice's cards lie in exile face
  -- down throughout, one that bob alone may look at and one that nobody may.
  Spec.it s "CR 400.2 / 406.3 the every-seat view shows a face exactly where some seat's own does, at any question of a bot game" $ do
    matchup <- BotSpec.bears s registry
    piker <- S.printingOf s registry "Goblin Piker"
    let hiding lookers gs0 =
          let (oid, gs) = S.addObjectIn Zone.Exile piker S.alice gs0
           in (oid, gs {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True, Object.exileLookers = lookers}) oid (GameState.objects gs)})
        faces viewpoint gs = Map.mapMaybe (\o -> let shown = (ObjectView.characteristics o, ObjectView.face o) in if shown == (Nothing, Nothing) then Nothing else Just shown) (Wording.objects ((PlayerView.viewFor viewpoint gs) {PlayerView.Type.seats = fmap (\seat -> seat {SeatView.knownHand = []}) (PlayerView.Type.seats (PlayerView.viewFor viewpoint gs))}))
        check gs0 =
          let (looked, g1) = hiding (Set.singleton (ExileLooker.ThePlayer S.bob)) gs0
              (unlooked, gs) = hiding Set.empty g1
              seen = faces Viewpoint.EverySeat gs
              own = Map.unions (fmap (\pid -> faces (Viewpoint.Seat pid) gs) (Map.keys (GameState.players gs)))
           in (seen == own, Map.member looked seen, Map.member unlooked seen, Map.member unlooked (faces Viewpoint.Everything gs))
        results = fmap check (botGame matchup)
    Spec.assertGtWith s "questions checked" (Foldable.length results) 100
    Spec.assertEqWith s "the seats' faces; bob's look; nobody's; everything's" (Set.fromList results) (Set.singleton (True, True, False, True))
  Spec.it s "CR 400.2 the public view shows neither hand, and a card once it is revealed" $ do
    gs <- started s registry
    held <- maybe (Spec.assertFailure s "bob holds no card") pure (Maybe.listToMaybe (Game.zoneMembers Zone.Hand S.bob gs))
    let hands viewpoint g = fmap (fmap ObjectView.object . SeatView.hand) (PlayerView.Type.seats (PlayerView.viewFor viewpoint g))
        revealed = gs {GameState.objects = Map.adjust (\o -> o {Object.revealed = Set.singleton RevealWindow.UntilPriority}) held (GameState.objects gs)}
    Spec.assertEqWith s "neither hand" (hands Viewpoint.Public gs) [[], []]
    Spec.assertEqWith s "their sizes" (fmap SeatView.handSize (PlayerView.Type.seats (PlayerView.viewFor Viewpoint.Public gs))) [7, 7]
    Spec.assertEqWith s "the card revealed" (hands Viewpoint.Public revealed) [[], [held]]
    Spec.assertEqWith s "every seat's shows both" (fmap Foldable.length (hands Viewpoint.EverySeat gs)) [7, 7]
  Spec.it s "CR 401.2 / 904.3 only the whole view names a library and a scheme deck, top first" $ do
    begun <- started s registry
    forces <- S.printingOf s registry "All in Good Time"
    delight <- S.printingOf s registry "Behold the Power of Destruction"
    let (first, g1) = S.addObjectIn Zone.Command forces S.alice begun
        (second, g2) = S.addObjectIn Zone.Command delight S.alice g1
        gs = g2 {GameState.command = Set.difference (GameState.command g2) (Set.fromList [first, second]), GameState.sideDecks = Map.singleton SideDeck.Scheme (Map.singleton S.alice (Seq.fromList [second, first]))}
        namesOf pid = foldMap (\oid -> Set.toList (Projection.namesOf oid gs)) (Game.zoneMembers Zone.Library pid gs)
        shown :: (SeatView.SeatView -> a) -> Viewpoint.Viewpoint -> [a]
        shown field viewpoint = fmap field (PlayerView.Type.seats (PlayerView.viewFor viewpoint gs))
    Spec.assertEqWith s "each library" (shown SeatView.libraryNames Viewpoint.Everything) (fmap namesOf [S.alice, S.bob])
    Spec.assertBool s (not (Foldable.any Foldable.null (shown SeatView.libraryNames Viewpoint.Everything))) "neither empty"
    Spec.assertEqWith s "no library card in full" (shown SeatView.library Viewpoint.Everything) [[], []]
    Spec.assertEqWith s "the scheme deck" (shown SeatView.sideDeckNames Viewpoint.Everything) [Map.singleton SideDeck.Scheme [S.printingName delight, S.printingName forces], Map.empty]
    Foldable.for_ [Viewpoint.Seat S.alice, Viewpoint.Public, Viewpoint.EverySeat] $ \viewpoint -> do
      Spec.assertEqWith s "no library named" (shown SeatView.libraryNames viewpoint) [[], []]
      Spec.assertEqWith s "no scheme deck named" (shown SeatView.sideDeckNames viewpoint) [Map.empty, Map.empty]
  Spec.it s "CR 121.1 the whole view logs every event, the moves no seat saw included" $ do
    gs <- started s registry
    let logged viewpoint = PlayerView.Type.witnessed (PlayerView.viewFor viewpoint gs)
    Spec.assertEqWith s "every event" (logged Viewpoint.Everything) (Foldable.toList (Turn.runningLog gs))
    Spec.assertBool s (Foldable.length (logged Viewpoint.EverySeat) < Foldable.length (logged Viewpoint.Everything)) "the cards drawn moved unseen"
  Spec.it s "a view of no seat's names no viewer and none of a seat's own memory, and each round-trips" $ do
    begun <- started s registry
    let gs = begun {GameState.bookkeeping = (GameState.bookkeeping begun) {Bookkeeping.undone = Map.singleton S.alice Undoing.UnpaidCost}}
        view viewpoint = PlayerView.viewFor viewpoint gs
        about v = (PlayerView.Type.viewer v, PlayerView.Type.undone v)
    Spec.assertEqWith s "alice's own" (about (view (Viewpoint.Seat S.alice))) (Just S.alice, Just Undoing.UnpaidCost)
    Foldable.for_ [Viewpoint.Public, Viewpoint.EverySeat, Viewpoint.Everything] $ \viewpoint ->
      Spec.assertEqWith s (show viewpoint) (about (view viewpoint)) (Nothing, Nothing)
    Foldable.for_ [Viewpoint.Seat S.alice, Viewpoint.Public, Viewpoint.EverySeat, Viewpoint.Everything] $ \viewpoint ->
      Spec.assertEqWith s (show viewpoint <> " read back") (Codec.decode Codec.PlayerView.codec (Codec.encode Codec.PlayerView.codec (view viewpoint))) (Right (view viewpoint))
  -- CR 702.106f: perturbed renames every name it may not see to one name, so
  -- Summoner's Bond's two collapse into one, and bob's view must not move.
  Spec.it s "CR 702.106b / 702.106f a hidden agenda's names, and how many, reach no seat but its owner's" $ do
    action <- S.printingOf s registry "Immediate Action"
    bond <- S.printingOf s registry "Summoner's Bond"
    other <- S.printingOf s registry "Mindslaver"
    let named = CardName.MkCardName . Text.pack
        hidden printing names =
          let (oid, placed) = S.addObjectIn Zone.Command printing S.alice (Setup.emptyGame S.bothPlayers)
              chosen = Map.singleton Acquisition.Own (Map.singleton S.alice (Set.fromList (fmap named names)))
           in placed {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.HiddenAgenda, Object.chosen = (Object.chosen o) {ObjectChoices.names = chosen}}) oid (GameState.objects placed)}
        single = hidden action ["Grizzly Bears"]
        double = hidden bond ["Grizzly Bears", "Runeclaw Bear"]
    Spec.assertEqWith s "bob's view does not move" (snd (leaks other single)) []
    Spec.assertGtWith s "the agenda changed for bob" (fst (leaks other single)) 0
    Spec.assertEqWith s "nor when two names become one" (snd (leaks other double)) []
    Spec.assertGtWith s "the double agenda changed for bob" (fst (leaks other double)) 0
  Spec.it s "a secret commander, its colors and its tax reach no seat but its owner's" $ do
    isamaru <- S.printingOf s registry "Isamaru, Hound of Konda"
    other <- S.printingOf s registry "Mindslaver"
    let (oid, placed) = S.addObjectIn Zone.Command isamaru S.alice (Setup.emptyGame S.bothPlayers)
        promoted = Commander.promote oid placed
        cast = promoted {GameState.players = Map.adjust (\p -> p {Player.commanderCasts = Map.fromSet (const 2) (Player.commander p)}) S.alice (GameState.players promoted)}
        gs = Commander.hideAll cast
        shown board pid = Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.command (PlayerView.viewFor (Viewpoint.Seat pid) board))
        taxed board pid = Maybe.isJust (shown board pid >>= ObjectView.commanderTax)
    Spec.assertEqWith s "bob's view does not move" (snd (leaks other gs)) []
    Spec.assertGtWith s "the commander changed for bob" (fst (leaks other gs)) 0
    Spec.assertEqWith s "what it is, to each" (fmap (fmap (Maybe.isJust . ObjectView.face) . shown gs) [S.alice, S.bob]) [Just True, Just False]
    Spec.assertEqWith s "its tax, to each" (fmap (taxed gs) [S.alice, S.bob]) [True, False]
    Spec.assertEqWith s "and face up, to each" (fmap (taxed cast) [S.alice, S.bob]) [True, True]
  Spec.it s "CR 701.20a each opponent reveals their own commander to Illuminating Detective" $ do
    let secret pid name = (S.playerSetup pid) {Seat.command = Seq.singleton (S.cardSetup name) {Placement.commander = True, Placement.faceDown = Just FaceDownReason.SecretCommander}}
        seats =
          (S.playerSetup S.alice) {Seat.hand = Seq.singleton (S.aliased "ill" (S.cardSetup "Illuminating Detective")), Seat.manaPool = [ManaType.Colored Color.White, ManaType.Colored Color.White]}
            :| [secret S.bob "Isamaru, Hound of Konda", secret S.carol "Rograkh, Son of Rohgahh"]
        script = S.turn 1 [S.on S.precombatMain S.alice (S.castAction (S.aliasRef "ill") Choices.none), S.on S.precombatMain S.alice Move.Pass, S.on S.precombatMain S.alice Move.Pass]
    gs <- S.play s registry (S.board seats S.alice S.precombatMain) script S.priorityGame
    let revealers = do
          GameEvent.Revealed r <- S.eventsOf gs
          pure (Revealed.player r)
    Spec.assertEqWith s "bob, then carol" revealers [S.bob, S.carol]
  Spec.it s "CR 302.6 a creature its controller has not controlled since their turn began shows summoning sick, unless it has haste" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    goblin <- S.printingOf s registry "Raging Goblin"
    let (settledBears, placed) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (freshBears, withBears) = S.addPermanent bears S.alice placed
        (hasty, gs0) = S.addPermanent goblin S.alice withBears
        unsettle o = o {Object.sickness = Sickness.Sick}
        gs = gs0 {GameState.objects = Foldable.foldr (Map.adjust unsettle) (GameState.objects gs0) [freshBears, hasty]}
        sick oid = fmap ObjectView.summoningSick (Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)))
    Spec.assertEqWith s "settled" (sick settledBears) (Just False)
    Spec.assertEqWith s "fresh" (sick freshBears) (Just True)
    Spec.assertEqWith s "hasty" (sick hasty) (Just False)
  Spec.it s "CR 508.1b / 509.1a every seat sees what attacks what, and what blocks it" $ do
    let empty = Setup.emptyGame S.bothPlayers
        attacker = ObjectId.MkObjectId 5
        blocker = ObjectId.MkObjectId 6
        turn = GameState.turn empty
        gs = empty {GameState.turn = turn {TurnRegisters.combat = (TurnRegisters.combat turn) {Combat.attackers = Map.singleton attacker (AttackTarget.OfPlayer S.bob), Combat.blockers = Map.singleton attacker (Set.singleton blocker)}}}
    Spec.assertEqWith s "attackers" (PlayerView.Type.attackers (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)) (Map.singleton attacker (AttackTarget.OfPlayer S.bob))
    Spec.assertEqWith s "blockers" (PlayerView.Type.blockers (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)) (Map.singleton attacker (Set.singleton blocker))
  Spec.it s "an opponent's hand and library show only their sizes" $ do
    gs <- started s registry
    case seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat S.bob) gs) of
      Nothing -> Spec.assertFailure s "no seat for alice"
      Just seat -> do
        Spec.assertEqWith s "hand size" (SeatView.handSize seat) 7
        Spec.assertEqWith s "hand" (SeatView.hand seat) []
        Spec.assertEqWith s "library size" (SeatView.librarySize seat) (Natural.length (Game.zoneMembers Zone.Library S.alice gs))
  Spec.it s "CR 905.2b every seat sees a player's draft notes" $ do
    let named = CardName.MkCardName . Text.pack
        noted =
          Map.fromList
            [ (named "Lurking Automaton", Seq.fromList [DraftNote.Number 9, DraftNote.Number 3]),
              (named "Garbage Fire", Seq.singleton (DraftNote.Number 2)),
              (named "Regicide", Seq.fromList [DraftNote.Color Color.Red, DraftNote.Color Color.Blue]),
              (named "Smuggler Captain", Seq.singleton (DraftNote.Name (named "Goblin Piker"))),
              (named "Paliano Vanguard", Seq.singleton (DraftNote.CreatureType (Subtype.Listed ListedSubtype.Goblin))),
              (named "Cogwork Tracker", Seq.singleton (DraftNote.Player S.bob))
            ]
        empty = Setup.emptyGame S.bothPlayers
        gs = empty {GameState.players = Map.adjust (\p -> p {Player.draftNotes = noted}) S.alice (GameState.players empty)}
    Spec.assertEqWith s "bob sees alice's notes" (fmap SeatView.draftNotes (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat S.bob) gs))) (Just noted)
    let playing = empty {GameState.players = Map.adjust (\p -> p {Player.gameNotes = noted}) S.alice (GameState.players empty)}
    Spec.assertEqWith s "and those of this game" (fmap SeatView.gameNotes (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat S.bob) playing))) (Just noted)
    let secret = Map.singleton (named "Regicide") (Seq.singleton (DraftNote.Color Color.Green))
        hiding = playing {GameState.players = Map.adjust (\p -> p {Player.secretNotes = secret}) S.alice (GameState.players playing)}
        listed seat = fmap SeatView.gameNotes (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat seat) hiding))
    Spec.assertEqWith s "but not what she wrote in secret" (listed S.bob) (Just noted)
    Spec.assertEqWith s "which she does" (listed S.alice) (Just (Map.unionWith (<>) noted secret))
    Spec.assertEqWith s "and bob's own, none" (fmap SeatView.draftNotes (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat S.bob) gs))) (Just Map.empty)
  Spec.it s "a seat's own library is hidden from it too" $ do
    gs <- started s registry
    case seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat S.alice) gs) of
      Nothing -> Spec.assertFailure s "no seat for alice"
      Just seat -> do
        Spec.assertEqWith s "own library" (SeatView.library seat) []
        Spec.assertGtWith s "own library size" (SeatView.librarySize seat) 0
        Spec.assertEqWith s "own hand shown" (Foldable.length (SeatView.hand seat)) 7
  Spec.it s "a spell on the stack is seen by both seats" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (_, gs) = S.addObjectIn Zone.Stack piker S.alice (Setup.emptyGame S.bothPlayers)
        topOf pid = case PlayerView.Type.stack (PlayerView.viewFor (Viewpoint.Seat pid) gs) of
          top : _ -> ObjectView.characteristics top
          [] -> Nothing
    Spec.assertBool s (Maybe.isJust (topOf S.alice)) "alice sees it"
    Spec.assertBool s (Maybe.isJust (topOf S.bob)) "bob sees it"
  -- The board puts the ability on the stack by hand rather than through a
  -- card: a regression fence on the source's visibility, not a card-driven
  -- proof.
  Spec.it s "CR 113.7a an ability names its source only to a seat that may see it" $ do
    card <- S.cardOf s registry "Mindslaver"
    ability <- maybe (Spec.assertFailure s "Mindslaver has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    mindslaver <- S.printingOf s registry "Mindslaver"
    let (held, g1) = S.addHandCard mindslaver S.bob (Setup.emptyGame S.bothPlayers)
        (oid, g2) = Game.freshObjectId g1
        (ts, g3) = Game.freshTimestamp g2
        source = ActivatedAbilitySource.MkActivatedAbilitySource {ActivatedAbilitySource.source = held, ActivatedAbilitySource.ability = ability, ActivatedAbilitySource.delayed = Map.empty, ActivatedAbilitySource.acquisition = Acquisition.Own}
        gs =
          g3
            { GameState.objects = Map.insert oid (Object.newSettled S.bob (Source.OfAbility source) Zone.Stack ts) (GameState.objects g3),
              GameState.turn =
                (GameState.turn g3)
                  { TurnRegisters.stack = [oid]
                  }
            }
        abilityFor pid = fmap ObjectView.ability (PlayerView.Type.stack (PlayerView.viewFor (Viewpoint.Seat pid) gs))
        nameFor pid = let view = PlayerView.viewFor (Viewpoint.Seat pid) gs in Wording.named view oid
    Spec.assertEqWith s "alice is not told the hand card" (abilityFor S.alice) [Just (AbilityView.MkAbilityView Nothing Nothing (Just (StackedAbility.Activated ability)))]
    Spec.assertEqWith s "bob is" (abilityFor S.bob) [Just (AbilityView.MkAbilityView (Just held) Nothing (Just (StackedAbility.Activated ability)))]
    Spec.assertEqWith s "alice's drawing" (nameFor S.alice) (Text.pack "an ability")
    Spec.assertEqWith s "bob's drawing" (nameFor S.bob) (Text.pack "Mindslaver's ability")
  -- Alice casts Lava Axe for five, and her Summitfest Closing Ceremony's
  -- covercast triggers from where each board has it. Bob reads her hand only
  -- under his Telepathy.
  -- docs/decisions/whether-a-trigger-from-a-hidden-zone-is-put-on-the-stack-in-the-open.md
  Spec.it s "CR 400.2 a trigger from a hidden zone is shown to its controller and whoever saw its source" $ do
    mountain <- S.printingOf s registry "Mountain"
    axe <- S.printingOf s registry "Lava Axe"
    ceremony <- S.printingOf s registry "Summitfest Closing Ceremony"
    telepathy <- S.printingOf s registry "Telepathy"
    let lands = S.landsFor mountain S.alice 5 (Setup.emptyGame S.bothPlayers)
        triggered place board =
          let (_, holding) = place ceremony S.alice board
              (spell, staged) = S.addHandCard axe S.alice holding
           in S.runPure (aimedAt (== Recipient.ToPlayer S.bob)) (primedMain staged) (S.cast S.alice spell >> Engine.settleForPriority)
        inHand = triggered S.addHandCard lands
        inLibrary = triggered S.addLibraryCard lands
        inGraveyard = triggered S.addGraveyardCard lands
        underTelepathy = triggered S.addHandCard (snd (S.addPermanent telepathy S.bob lands))
        topFor viewpoint gs = Maybe.listToMaybe (PlayerView.Type.stack (PlayerView.viewFor viewpoint gs))
        shownTo viewpoint gs = fmap (\o -> (Maybe.isJust (ObjectView.characteristics o), fmap (Maybe.isJust . AbilityView.ability) (ObjectView.ability o))) (topFor viewpoint gs)
        whole = Just (True, Just True)
        concealed = Just (False, Just False)
        lineFor pid gs = let view = PlayerView.viewFor (Viewpoint.Seat pid) gs in fmap (Wording.describe Wording.unnamed view) (Maybe.listToMaybe (PlayerView.Type.stack view))
        logFor pid gs = let view = PlayerView.viewFor (Viewpoint.Seat pid) gs in Wording.events Wording.unnamed (Just pid) view (PlayerView.Type.witnessed view)
        -- Every record that carries the ability.
        toldOf pid gs = Foldable.any (\logged -> case LoggedEvent.event logged of GameEvent.AbilityTriggered {} -> True; GameEvent.TriggeredAbilityResolved {} -> True; GameEvent.TriggeredAbilityFinished {} -> True; _ -> False) (PlayerView.Type.witnessed (PlayerView.viewFor (Viewpoint.Seat pid) gs))
    Foldable.for_ [("hand", inHand), ("library", inLibrary)] $ \(zone, gs) -> do
      Spec.assertEqWith s (zone <> ": bob") (shownTo (Viewpoint.Seat S.bob) gs) concealed
      Spec.assertEqWith s (zone <> ": bob is told whose it is") (fmap ObjectView.controller (topFor (Viewpoint.Seat S.bob) gs)) (Just (Just S.alice))
      Spec.assertEqWith s (zone <> ": alice") (shownTo (Viewpoint.Seat S.alice) gs) whole
      Spec.assertEqWith s (zone <> ": the public") (shownTo Viewpoint.Public gs) concealed
      Spec.assertEqWith s (zone <> ": a view of everything") (shownTo Viewpoint.Everything gs) whole
      Spec.assertEqWith s (zone <> ": bob's stack line") (lineFor S.bob gs) (Just (Text.pack "a hidden ability"))
      Spec.assertBool s (Foldable.elem (Text.pack "Player 1 puts a hidden ability on the stack.") (logFor S.bob gs)) (zone <> ": bob's log says only that")
      Spec.assertBool s (not (Foldable.any (Text.isInfixOf (Text.pack "hidden ability")) (logFor S.alice gs))) (zone <> ": alice's log does not")
      let resolved = S.runPure S.identityAnswer gs Engine.Stack.resolveTop
      let yields pid = let view = PlayerView.viewFor (Viewpoint.Seat pid) gs in fmap (Set.toList . Yields.names) (topFor (Viewpoint.Seat pid) gs >>= Yields.yieldOf view)
      Spec.assertEqWith s (zone <> ": bob is offered no always passing for it") (yields S.bob) Nothing
      Spec.assertEqWith s (zone <> ": alice is") (yields S.alice) (Just [CardName.MkCardName (Text.pack "Summitfest Closing Ceremony")])
      let marks pid = do
            let view = PlayerView.viewFor (Viewpoint.Seat pid) resolved
            GameEvent.Resolving mark <- fmap LoggedEvent.event (PlayerView.Type.witnessed view)
            pure (Resolving.source mark, Wording.resolution Wording.unnamed (Just pid) view mark)
      Spec.assertEqWith s (zone <> ": bob's marks of its resolution") (Set.fromList (marks S.bob)) (Set.singleton (Nothing, Text.pack "Player 1's ability"))
      Spec.assertEqWith s (zone <> ": alice's") (Set.fromList (marks S.alice)) (Set.singleton (Nothing, Text.pack "Your Summitfest Closing Ceremony's ability"))
      let countered = S.runPure S.identityAnswer gs (Foldable.traverse_ (\o -> Event.counter Settle.none (ObjectView.object o) S.bob (ObjectView.object o)) (topFor Viewpoint.Everything gs))
      Spec.assertBool s (Foldable.elem (Text.pack "a hidden ability is countered.") (logFor S.bob countered)) (zone <> ": bob's log of it countered")
      Spec.assertBool s (Foldable.elem (Text.pack "Summitfest Closing Ceremony's ability is countered.") (logFor S.alice countered)) (zone <> ": alice's")
      Spec.assertBool s (toldOf S.alice resolved && not (toldOf S.bob resolved)) (zone <> ": no record tells bob which it was, once resolved")
    Foldable.for_ [("graveyard", inGraveyard), ("a hand shown by Telepathy", underTelepathy)] $ \(zone, gs) -> do
      Spec.assertEqWith s (zone <> ": bob") (shownTo (Viewpoint.Seat S.bob) gs) whole
      Spec.assertBool s (toldOf S.bob gs) (zone <> ": bob's log has it")
      Spec.assertBool s (not (Foldable.any (Text.isInfixOf (Text.pack "hidden ability")) (logFor S.bob gs))) (zone <> ": and calls it no hidden one")
    Spec.assertEqWith s "a hand shown by Telepathy: the public" (shownTo Viewpoint.Public underTelepathy) whole
    Foldable.for_ [("hand", inHand), ("library", inLibrary)] $ \(zone, gs) -> do
      Spec.assertEqWith s (zone <> ": alice's stack line") (lineFor S.alice gs) (Just (Text.pack "Summitfest Closing Ceremony's ability"))
      Spec.assertBool s (Foldable.elem (Text.pack "Summitfest Closing Ceremony's ability triggers.") (logFor S.alice gs)) (zone <> ": alice's log")
    -- The Ceremony cast in the open with its own trigger still waiting.
    island <- S.printingOf s registry "Island"
    let (held, holding) = S.addHandCard ceremony S.alice (S.landsFor island S.alice 6 (S.landsFor mountain S.alice 1 lands))
        (spell, staged) = S.addHandCard axe S.alice holding
        moved = S.runPure (aimedAt (== Recipient.ToPlayer S.bob)) (primedMain staged) (S.cast S.alice spell >> Engine.settleForPriority >> S.cast S.alice held)
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) moved
    Spec.assertEqWith s "still hidden once its source has moved" (fmap (Wording.describe Wording.unnamed view) (take 2 (PlayerView.Type.stack view))) (fmap Text.pack ["Summitfest Closing Ceremony", "a hidden ability"])
  -- CR 113.7a: alice activates Ajani Goldmane's second loyalty ability, and
  -- bob's stack line tells it from the other two.
  Spec.it s "CR 113.7a an ability on the stack shows every seat which of its source's abilities it is" $ do
    card <- S.cardOf s registry "Ajani Goldmane"
    ajani <- S.printingOf s registry "Ajani Goldmane"
    minus <- case Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card)) of
      [_, second, _] -> pure second
      _ -> Spec.assertFailure s "Ajani Goldmane has not three activated abilities"
    let (walker, placed) = S.addPermanent ajani S.alice (Setup.emptyGame S.bothPlayers)
        staged =
          Game.overTurn
            ( \registers ->
                registers
                  { TurnRegisters.priority = Just S.alice
                  }
            )
            (S.addCounter CounterKind.Loyalty 4 walker placed)

        gs = S.runPure S.identityAnswer staged (Activate.activateAbility S.alice walker minus)
        stackFor pid = let view = PlayerView.viewFor (Viewpoint.Seat pid) gs in fmap (Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)
    Spec.assertEqWith s "bob reads its text" (stackFor S.bob) [Text.pack "Ajani Goldmane's ability \"[\8722\&1]: Put a +1/+1 counter on each creature you control and they gain vigilance until end of turn.\""]
  -- CR 601.2c: alice's Searing Spear, cast at bob's Goblin Piker, names its
  -- target to bob, in bob's view and as its stack entry is worded.
  Spec.it s "CR 601.2c a spell on the stack shows every seat its target" $ do
    mountain <- S.printingOf s registry "Mountain"
    spear <- S.printingOf s registry "Searing Spear"
    piker <- S.printingOf s registry "Goblin Piker"
    let (victim, withPiker) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        (spell, staged) = S.addHandCard spear S.alice (S.landsFor mountain S.alice 2 withPiker)
        gs = S.runPure (aimedAt ((== Just victim) . Recipient.objectOf)) staged (S.cast S.alice spell)
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
    Spec.assertEqWith s "bob is told the target" (fmap ObjectView.targets (PlayerView.Type.stack view)) [[Recipient.ToCreature victim]]
    Spec.assertEqWith s "CR 700.2 a spell of one mode is not modal" (fmap ObjectView.modes (PlayerView.Type.stack view)) [Seq.empty]
    Spec.assertEqWith s "bob's wording names it" (fmap (Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)) [Text.pack "Searing Spear targeting Goblin Piker"]
  -- CR 602.2b: alice's Prodigal Sorcerer's ability, aimed at bob, names bob,
  -- its source and its text as its stack entry is worded.
  Spec.it s "CR 602.2b an ability on the stack shows every seat its target" $ do
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    card <- S.cardOf s registry "Prodigal Sorcerer"
    ability <- maybe (Spec.assertFailure s "Prodigal Sorcerer has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (source, placed) = S.addPermanent sorcerer S.alice (Setup.emptyGame S.bothPlayers)
        gs =
          snd
            ( Engine.runGamePure
                (aimedAt (== Recipient.ToPlayer S.bob))
                placed
                  { GameState.turn =
                      (GameState.turn placed)
                        { TurnRegisters.priority = Just S.alice
                        }
                  }
                (Activate.activateAbility S.alice source ability)
            )
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
    Spec.assertEqWith s "bob is told the target" (fmap ObjectView.targets (PlayerView.Type.stack view)) [[Recipient.ToPlayer S.bob]]
    Spec.assertEqWith s "bob's wording names it" (fmap (Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)) [Text.pack "Prodigal Sorcerer's ability \"{T}: Prodigal Sorcerer deals 1 damage to any target.\" targeting Player 2"]
  -- CR 603.3c, and Outlaws' Merriment's ruling on a mode drawn at random:
  -- alice attacks with Typhoid Mary having discarded nothing, and the draw picks
  -- her third mode. Her trigger's whole text does not render, so the mode is all
  -- its stack entry says.
  Spec.it s "CR 603.3c a trigger on the stack shows every seat the mode drawn for it" $ do
    mary <- S.printingOf s registry "Typhoid Mary, Fractured"
    let (board, _, _) = S.combatBoardOf [mary] []
        attacked = S.runPure S.aggressiveAnswer board (Engine.Combat.declareAttackers S.manaPerformer S.alice)
        drawing :: Prompt.Prompt r -> r
        drawing p = case p of
          Prompt.RandomNumber _ greatest -> greatest
          _ -> S.identityAnswer p
        gs = S.runPure drawing attacked Engine.placePendingTriggers
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
          words' = Text.pack "Each opponent loses 2 life and you gain 2 life."
      Spec.assertEqWith s "the mode" (fmap ObjectView.modes (PlayerView.Type.stack view)) [Seq.singleton (ModeIndex.MkModeIndex 2)]
      Spec.assertEqWith s "the text client's line" (fmap (Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)) [Text.pack "Typhoid Mary, Fractured's ability with mode \"" <> words' <> Text.pack "\""]
      Spec.assertEqWith s "the web client's stack entry" (fmap (Web.Card.stackDetail Wording.unnamed Map.empty view) (PlayerView.Type.stack view)) [[Text.pack "Mode: " <> words']]
  -- CR 601.2b / 700.2d: alice's Fiery Confluence, its second mode chosen twice.
  Spec.it s "CR 700.2d a spell on the stack shows every seat its modes, one chosen twice as two" $ do
    gs <- castModal s registry "Fiery Confluence" "Mountain" 4 [0, 1, 1]
    let view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
        each = "Fiery Confluence deals 1 damage to each creature."
        opponents = "Fiery Confluence deals 2 damage to each opponent."
    Spec.assertEqWith s "the modes" (fmap ObjectView.modes (PlayerView.Type.stack view)) [Seq.fromList (fmap ModeIndex.MkModeIndex [0, 1, 1])]
    Spec.assertEqWith s "the text client's line" (fmap (Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)) [Text.pack ("Fiery Confluence with modes \"" <> each <> "\", \"" <> opponents <> "\" and \"" <> opponents <> "\"")]
    Spec.assertEqWith s "the web client's sheet" (Foldable.concatMap (filter (Text.isPrefixOf (Text.pack "Mode")) . Web.Card.status False Wording.unnamed Map.empty view) (PlayerView.Type.stack view)) (fmap (Text.pack . ("Mode: " <>)) [each, opponents, opponents])
  -- CR 602.2b / 601.2b: alice, with five Forests, activates Helix Pinnacle's
  -- "{X}: Put X tower counters on this enchantment." with X = 3.
  Spec.it s "CR 602.2b an ability on the stack shows every seat its X" $ do
    pinnacle <- S.printingOf s registry "Helix Pinnacle"
    card <- S.cardOf s registry "Helix Pinnacle"
    forest <- S.printingOf s registry "Forest"
    ability <- maybe (Spec.assertFailure s "Helix Pinnacle has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (source, placed) = S.addPermanent pinnacle S.alice (S.landsFor forest S.alice 5 (Setup.emptyGame S.bothPlayers))
        announcing :: Prompt.Prompt r -> r
        announcing p = case p of
          Prompt.ChooseX {} -> XDecision.Announces 3
          _ -> S.identityAnswer p
        gs = S.runPure announcing (Game.overTurn (\registers -> registers {TurnRegisters.priority = Just S.alice}) placed) (Activate.activateAbility S.alice source ability)
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
      Spec.assertEqWith s "X" (fmap ObjectView.announcedX (PlayerView.Type.stack view)) [Just 3]
      Spec.assertBool s (Foldable.all (Text.isSuffixOf (Text.pack " with X = 3") . Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)) "the text client's line"
      Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack "X is 3") . Web.Card.stackDetail Wording.unnamed Map.empty view) (PlayerView.Type.stack view)) "the web client's stack entry"
  -- CR 603.3d: Elvish Visionary's trigger announces no X, though the 0 its
  -- entering inherits (CR 107.3m) is bound on it.
  Spec.it s "CR 603.3d a trigger on the stack shows no X" $ do
    visionary <- S.printingOf s registry "Elvish Visionary"
    forest <- S.printingOf s registry "Forest"
    let (spell, staged) = S.addHandCard visionary S.alice (S.landsFor forest S.alice 2 (Setup.emptyGame S.bothPlayers))
        gs = S.runPure S.identityAnswer staged (S.cast S.alice spell >> Engine.Stack.resolveTop >> Engine.placePendingTriggers)
        stack = PlayerView.Type.stack (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)
    Spec.assertEqWith s "no X" (fmap (\o -> (Maybe.isJust (ObjectView.ability o), ObjectView.announcedX o)) stack) [(True, Nothing)]
  -- CR 601.2d: alice's Forked Lightning gives bob's Goblin Piker 1 of its 4
  -- damage and his Hill Giant 3.
  Spec.it s "CR 601.2d a spell on the stack shows every seat how it is divided" $ do
    mountain <- S.printingOf s registry "Mountain"
    forked <- S.printingOf s registry "Forked Lightning"
    piker <- S.printingOf s registry "Goblin Piker"
    giant <- S.printingOf s registry "Hill Giant"
    let (first, onePlaced) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        (second, bothPlaced) = S.addPermanent giant S.bob onePlaced
        (spell, staged) = S.addHandCard forked S.alice (S.landsFor mountain S.alice 4 bothPlaced)
        shares = Map.fromList [(Recipient.ToCreature first, 1), (Recipient.ToCreature second, 3)]
        dividing :: Prompt.Prompt r -> r
        dividing p = case p of
          Prompt.ChooseDivision {} -> shares
          _ -> aimedAt (const True) p
        gs = S.runPure dividing staged (S.cast S.alice spell)
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
    Spec.assertEqWith s "the division" (fmap ObjectView.divisions (PlayerView.Type.stack view)) [Seq.singleton shares]
    Spec.assertEqWith s "no X" (fmap ObjectView.announcedX (PlayerView.Type.stack view)) [Nothing]
    Spec.assertEqWith s "the text client's line" (fmap (Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)) [Text.pack "Forked Lightning targeting Goblin Piker (1) and Hill Giant (3)"]
    Spec.assertEqWith s "the web client's stack entry" (Foldable.concatMap (filter (Text.isPrefixOf (Text.pack "Targeting")) . Web.Card.stackDetail Wording.unnamed Map.empty view) (PlayerView.Type.stack view)) [Text.pack "Targeting Goblin Piker (1) and Hill Giant (3)"]
  -- CR 508.1e / 702.22c: alice attacks with Benalish Hero and Grizzly Bears as a
  -- band and Hill Giant alone; CR 702.22f, the Hero then leaves combat.
  Spec.it s "CR 508.1e an attack shows every seat its bands" $ do
    hero <- S.printingOf s registry "Benalish Hero"
    bears <- S.printingOf s registry "Grizzly Bears"
    giant <- S.printingOf s registry "Hill Giant"
    let (board, attackers, _) = S.combatBoardOf [hero, bears, giant] []
        banded = Set.fromList (take 2 attackers)
        banding :: Prompt.Prompt r -> r
        banding p = case p of
          Prompt.DeclareBands {} -> [banded]
          _ -> S.aggressiveAnswer p
        attacked = S.runPure banding board (Engine.Combat.declareAttackers S.manaPerformer S.alice)
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) attacked
        bandLine = filter (Text.isPrefixOf (Text.pack "In a band")) . Web.Card.status False Wording.unnamed Map.empty view
    Spec.assertEqWith s "all three attack" (Map.keys (PlayerView.Type.attackers view)) attackers
    Spec.assertEqWith s "the band" (PlayerView.Type.bands view) [banded]
    Spec.assertEqWith s "the web client's sheets" (fmap bandLine (PlayerView.Type.battlefield view)) [[Text.pack "In a band with Grizzly Bears"], [Text.pack "In a band with Benalish Hero"], []]
    Foldable.for_ (take 1 attackers) $ \gone ->
      Spec.assertEqWith s "CR 702.22f the band is gone with the Hero" (PlayerView.Type.bands (PlayerView.viewFor (Viewpoint.Seat S.bob) (Game.removeFromCombat gone attacked))) []
  -- Archdruid's Charm's first mode does not render, so its card's bullet says
  -- it where the card data is to hand, and its number where it is not.
  Spec.it s "CR 700.2 a mode that does not render shows as its card's bullet, or its number" $ do
    card <- S.cardOf s registry "Archdruid's Charm"
    gs <- castModal s registry "Archdruid's Charm" "Forest" 3 [0]
    let view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
        texts = Web.Card.written (const (Right (Just card) :: Either () (Maybe Card.Card))) view
        modesIn held = Foldable.concatMap (filter (Text.isPrefixOf (Text.pack "Mode")) . Web.Card.stackDetail Wording.unnamed held view) (PlayerView.Type.stack view)
    Spec.assertEqWith s "its bullet" (modesIn texts) [Text.pack "Mode: Search your library for a creature or land card and reveal it. Put it onto the battlefield tapped if it's a land card. Otherwise, put it into your hand. Then shuffle."]
    Spec.assertEqWith s "its number" (modesIn Map.empty) [Text.pack "Mode: 1"]
    Spec.assertEqWith s "the text client's line" (fmap (Wording.describe Wording.unnamed view) (PlayerView.Type.stack view)) [Text.pack "Archdruid's Charm with mode 1"]
  Spec.it s "CR 400.2 / 407.2 a card in a player's ante shows in full to every seat" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, gs) = S.addObjectIn Zone.Ante piker S.alice (Setup.emptyGame S.bothPlayers)
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
        anted = foldMap SeatView.ante (seatOf S.alice view)
    Spec.assertEqWith s "bob sees alice's ante card face up" (fmap (fmap ProjectedCharacteristics.names . ObjectView.characteristics) anted) [Just (Set.singleton (S.printingName piker))]
    Spec.assertEqWith s "bob's wording places it in her ante" (Wording.choosable Wording.unnamed view oid) (Text.pack "Player 1's Goblin Piker 2/1, in the ante")
  Spec.it s "CR 406.3 a card exiled face down shows its owner nothing of itself" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, placed) = S.addObjectIn Zone.Exile piker S.alice (Setup.emptyGame S.bothPlayers)
        gs = placed {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True}) oid (GameState.objects placed)}
        exiled pid = foldMap SeatView.exile (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat pid) gs))
    Spec.assertEqWith s "listed" (fmap ObjectView.object (exiled S.alice)) [oid]
    Spec.assertEqWith s "face down" (fmap ObjectView.characteristics (exiled S.alice)) [Nothing]
    Spec.assertEqWith s "face down to bob" (fmap ObjectView.characteristics (exiled S.bob)) [Nothing]
    Spec.assertEqWith s "no look" (fmap ObjectView.face (exiled S.alice <> exiled S.bob)) [Nothing, Nothing]
  Spec.it s "CR 406.3 a card exiled face down shows the card only to a seat that may look at it" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, placed) = S.addObjectIn Zone.Exile piker S.alice (Setup.emptyGame S.bothPlayers)
        gs = placed {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True, Object.exileLookers = Set.singleton (ExileLooker.ThePlayer S.bob)}) oid (GameState.objects placed)}
        exiled pid = foldMap SeatView.exile (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat pid) gs))
    Spec.assertEqWith s "bob looks at the card" (fmap (fmap ProjectedCharacteristics.names . ObjectView.face) (exiled S.bob)) [Just (Set.singleton (S.printingName piker))]
    Spec.assertEqWith s "its owner may not" (fmap ObjectView.face (exiled S.alice)) [Nothing]
    Spec.assertEqWith s "CR 406.3a it has no characteristics to either" (fmap ObjectView.characteristics (exiled S.alice <> exiled S.bob)) [Nothing, Nothing]
    let left = gs {GameState.players = Map.adjust (\p -> p {Player.status = Status.Departed Departure.Type.Conceded}) S.bob (GameState.players gs)}
        facesTo viewpoint = fmap (Maybe.isJust . ObjectView.face) (foldMap SeatView.exile (seatOf S.alice (PlayerView.viewFor viewpoint left)))
    Spec.assertEqWith s "once bob has left, some seat's still" (facesTo Viewpoint.EverySeat) [True]
    Spec.assertEqWith s "and never public" (facesTo Viewpoint.Public) [False]
  -- The pair differs in the card alice foretells under her Dream Devourer and
  -- in nothing else: Hill Giant, {3}{R} and no foretell, takes the Devourer's
  -- grant; Augury Raven keeps its printed {1}{U}, which CR 702.143e leaves out.
  Spec.it s "CR 702.143e a foretold card shows the foretell cost Dream Devourer gave it" $ do
    mountain <- S.printingOf s registry "Mountain"
    devourer <- S.printingOf s registry "Dream Devourer"
    giant <- S.printingOf s registry "Hill Giant"
    raven <- S.printingOf s registry "Augury Raven"
    let foretold card =
          let (cardId, g1) = S.addHandCard card S.alice (S.landsInPlay mountain 4)
              (_, g2) = S.addPermanent devourer S.alice g1
              gs =
                g2
                  { GameState.turn =
                      (GameState.turn g2)
                        { TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.phase = Phase.PrecombatMain,
                          TurnRegisters.priority = Just S.alice
                        }
                  }
           in S.runPure (foretelling cardId) gs Engine.priorityLoop
        exiled pid gs = foldMap SeatView.exile (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat pid) gs))
        reduced = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])
        line = Text.pack "Foretell cost: its mana cost reduced by {2}"
        drawn gs = fmap (either (const False) (Foldable.elem line) . Wording.details Wording.unnamed (const (Right Nothing)) (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)) (exiled S.alice gs)
    Spec.assertEqWith s "the Giant was foretold" (fmap (fmap ProjectedCharacteristics.names . ObjectView.face) (exiled S.alice (foretold giant))) [Just (Set.singleton (S.printingName giant))]
    Spec.assertEqWith s "CR 702.143e alice sees the {2} the Devourer took off the Giant" (fmap ObjectView.foretellCostReduction (exiled S.alice (foretold giant))) [reduced]
    Spec.assertEqWith s "and her drawing names it" (drawn (foretold giant)) [True]
    Spec.assertEqWith s "CR 406.3 bob, who may not look at the card, does not" (fmap ObjectView.foretellCostReduction (exiled S.bob (foretold giant))) [Nothing]
    Spec.assertEqWith s "the Raven was foretold" (fmap (fmap ProjectedCharacteristics.names . ObjectView.face) (exiled S.alice (foretold raven))) [Just (Set.singleton (S.printingName raven))]
    Spec.assertEqWith s "and shows alice only its printed cost" (fmap ObjectView.foretellCostReduction (exiled S.alice (foretold raven))) [Nothing]
  Spec.it s "CR 708.2 / 708.5 a face-down permanent shows every seat a nameless 2/2 and its controller the card" $ do
    tracker <- S.printingOf s registry "Ainok Tracker"
    let (oid, placed) = S.addPermanent tracker S.alice (Setup.emptyGame S.bothPlayers)
        gs = placed {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Morphed}) oid (GameState.objects placed)}
    other <- S.printingOf s registry "Mindslaver"
    faceDownViews s tracker other gs PlayerView.Type.battlefield
  Spec.it s "CR 708.2 / 708.5 a face-down spell shows every seat a nameless 2/2 and its controller the card" $ do
    tracker <- S.printingOf s registry "Ainok Tracker"
    let (oid, placed) = S.addObjectIn Zone.Stack tracker S.alice (Setup.emptyGame S.bothPlayers)
        gs = placed {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Morphed}) oid (GameState.objects placed)}
    other <- S.printingOf s registry "Mindslaver"
    faceDownViews s tracker other gs PlayerView.Type.stack
  -- CR 607.2a: Banisher Priest's link, on both ends and to both seats, gone
  -- with the Priest (CR 400.7).
  Spec.it s "CR 607.2a a card exiled with Banisher Priest links to it until the Priest leaves" $ do
    plains <- S.printingOf s registry "Plains"
    priestCard <- S.printingOf s registry "Banisher Priest"
    giant <- S.printingOf s registry "Hill Giant"
    let (victim, withGiant) = S.addPermanent giant S.bob (Setup.emptyGame S.bothPlayers)
        (spell, staged) = S.addHandCard priestCard S.alice (S.landsFor plains S.alice 3 withGiant)
        aimed = (== Just victim) . Recipient.objectOf
        exiled = S.runPure (aimedAt aimed) (S.runPure (aimedAt aimed) (primedMain staged) (S.cast S.alice spell)) Engine.priorityLoop
        plain = Web.Board.MkMarks (\o -> Web.Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        priest = Foldable.find ((== Just (S.printingName priestCard)) . fmap S.nameOf . (\x -> Game.cardOf x exiled)) (Set.toList (GameState.battlefield exiled))
    case priest of
      Nothing -> Spec.assertFailure s "the Priest should be on the battlefield"
      Just priestId -> do
        Foldable.for_ [S.alice, S.bob] $ \pid -> do
          let view = PlayerView.viewFor (Viewpoint.Seat pid) exiled
              seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
              held = foldMap SeatView.exile (seatOf S.bob view)
              sheet oid = foldMap (Web.Card.status False Wording.unnamed Map.empty view) (Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield view <> held))
          Spec.assertEqWith s (seat <> "the Giant links to the Priest") (fmap ObjectView.links held) [Seq.fromList [ObjectLink.ExiledWith priestId, ObjectLink.ReturnsWhenLeaves priestId]]
          Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack "Exiled with Banisher Priest") . sheet . ObjectView.object) held && not (Foldable.null held)) (seat <> "the Giant's sheet names the Priest")
          Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack "Returns when Banisher Priest leaves the battlefield") . sheet . ObjectView.object) held) (seat <> "and says what returns it")
          Spec.assertBool s (Foldable.elem (Text.pack "Exiled with it: Hill Giant") (sheet priestId)) (seat <> "the Priest's sheet names the Giant")
          Spec.assertBool s (Foldable.elem (Text.pack "Returns when it leaves the battlefield: Hill Giant") (sheet priestId)) (seat <> "and what it will return")
          Spec.assertEqWith s (seat <> "a hover on the Priest lights the Giant") (Web.Card.linkedTo view priestId) (Set.fromList (fmap ObjectView.object held))
          Spec.assertEqWith s (seat <> "and the board marks its tile") (fmap (Web.Card.marks . Web.Board.object (Web.Board.linking view priestId plain)) held) [["linked"]]
        let destroyed = S.runPure S.identityAnswer exiled (Event.destroy Settle.none Regenerability.Regenerable [priestId])
            gone = S.runPure S.identityAnswer destroyed Engine.priorityLoop
            linksIn view = foldMap (Foldable.toList . ObjectView.links) (Map.elems (Wording.objects view))
        Spec.assertEqWith s "CR 610.3 / 400.7 the Priest gone and the Giant not yet back, the Giant links to nothing" (fmap ObjectView.links (foldMap SeatView.exile (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat S.bob) destroyed)))) [Seq.empty]
        Spec.assertEqWith s "CR 400.7 once the Priest leaves, no object links to anything" (linksIn (PlayerView.viewFor (Viewpoint.Seat S.bob) gone)) []
  -- A dead source's link shows nothing: Oblivion Ring destroyed, its return
  -- trigger not yet resolved, leaves the card in exile with no link.
  Spec.it s "CR 607.2a / 400.7 a card exiled with a permanent that has left links to nothing" $ do
    plains <- S.printingOf s registry "Plains"
    ring <- S.printingOf s registry "Oblivion Ring"
    giant <- S.printingOf s registry "Hill Giant"
    let (victim, withGiant) = S.addPermanent giant S.bob (Setup.emptyGame S.bothPlayers)
        (spell, staged) = S.addHandCard ring S.alice (S.landsFor plains S.alice 3 withGiant)
        aimed = (== Just victim) . Recipient.objectOf
        exiled = S.runPure (aimedAt aimed) (S.runPure (aimedAt aimed) (primedMain staged) (S.cast S.alice spell)) Engine.priorityLoop
        ringId = Foldable.find ((== Just (S.printingName ring)) . fmap S.nameOf . (\x -> Game.cardOf x exiled)) (Set.toList (GameState.battlefield exiled))
        held gs = foldMap SeatView.exile (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat S.bob) gs))
    case ringId of
      Nothing -> Spec.assertFailure s "the Ring should be on the battlefield"
      Just ringOid -> do
        let destroyed = S.runPure S.identityAnswer exiled (Event.destroy Settle.none Regenerability.Regenerable [ringOid])
        Spec.assertEqWith s "while the Ring lives, the Giant links to it" (fmap ObjectView.links (held exiled)) [Seq.singleton (ObjectLink.ExiledWith ringOid)]
        Spec.assertEqWith s "once it has left, the Giant, still in exile, links to nothing" (fmap ObjectView.links (held destroyed)) [Seq.empty]
  -- Palace Jailer's exile names no object, so it is an event on the card's
  -- sheet and not a link.
  Spec.it s "CR 610.3 a creature Palace Jailer exiled says an opponent's crowning returns it" $ do
    plains <- S.printingOf s registry "Plains"
    jailer <- S.printingOf s registry "Palace Jailer"
    giant <- S.printingOf s registry "Hill Giant"
    let (victim, withGiant) = S.addPermanent giant S.bob (Setup.emptyGame S.bothPlayers)
        (spell, staged) = S.addHandCard jailer S.alice (S.landsFor plains S.alice 4 withGiant)
        aimed = (== Just victim) . Recipient.objectOf
        jailed = S.runPure (aimedAt aimed) (S.runPure (aimedAt aimed) (primedMain staged) (S.cast S.alice spell)) Engine.priorityLoop
        freed = S.runPure S.identityAnswer (Monarch.crown Crown.Monarch S.bob jailed) Engine.settleForPriority
    case fmap ObjectView.object (foldMap SeatView.exile (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat S.bob) jailed))) of
      [prisoner] -> do
        Foldable.for_ [S.alice, S.bob] $ \pid -> do
          Spec.assertEqWith s (seatWords pid <> "what returns it") (awaitingOf pid jailed prisoner) (Just (AwaitedEvent.OpponentCrowned S.alice))
          Spec.assertEqWith s (seatWords pid <> "its sheet") (comebacks pid jailed) [Text.pack "Returns when an opponent of Player 1 becomes the monarch"]
          Spec.assertEqWith s (seatWords pid <> "CR 726 once bob is the monarch, no sheet says so") (comebacks pid freed) []
        Spec.assertEqWith s "the Giant is back" (Foldable.length (permanentsNamed "Hill Giant" freed)) 1
      held -> Spec.assertFailure s ("one card should be exiled: " <> show held)
  -- Oubliette's phase-out is the link Banisher Priest's exile is, worded for
  -- a phase-in on both ends.
  Spec.it s "CR 610.4 a creature Oubliette phased out links to it until Oubliette leaves" $ do
    swamp <- S.printingOf s registry "Swamp"
    oubliette <- S.printingOf s registry "Oubliette"
    giant <- S.printingOf s registry "Hill Giant"
    let (victim, withGiant) = S.addPermanent giant S.bob (Setup.emptyGame S.bothPlayers)
        (spell, staged) = S.addHandCard oubliette S.alice (S.landsFor swamp S.alice 3 withGiant)
        aimed = (== Just victim) . Recipient.objectOf
        phased = S.runPure (aimedAt aimed) (S.runPure (aimedAt aimed) (primedMain staged) (S.cast S.alice spell)) Engine.priorityLoop
    case permanentsNamed "Oubliette" phased of
      [holder] -> do
        linkedBoth s phased victim (ObjectLink.ReturnsWhenLeaves holder) "Phases in when Oubliette leaves the battlefield" "Phases in when it leaves the battlefield: Hill Giant"
        let away = Phasing.phaseOut (PhasedOut.Directly S.alice) holder phased
            left = destroying holder phased
            back = S.runPure S.identityAnswer left Engine.settleForPriority
        Foldable.for_ [S.alice, S.bob] $ \pid -> do
          Spec.assertEqWith s (seatWords pid <> "CR 702.26d Oubliette phased out has not left") (linksOf pid away victim) [ObjectLink.ReturnsWhenLeaves holder]
          Spec.assertEqWith s (seatWords pid <> "CR 400.7 Oubliette gone and the Giant not yet back, it links to nothing") (linksOf pid left victim) []
          Spec.assertEqWith s (seatWords pid <> "once it phases in, no sheet says so") (comebacks pid back) []
        Spec.assertBool s (Set.member victim (GameState.battlefield back)) "the Giant is back"
      held -> Spec.assertFailure s ("one Oubliette should be on the battlefield: " <> show held)
  Spec.it s "CR 610.4 a creature Unyaro phased out says a planeswalk phases it in" $ do
    let stocked pid plane = (S.playerSetup pid) {Seat.library = Seq.fromList (replicate 3 (S.cardSetup "Forest")), Seat.sideDecks = Map.singleton SideDeck.Planar (Seq.singleton (S.cardSetup plane))}
        setup =
          S.board
            ( (stocked S.alice "Unyaro") {Seat.battlefield = Seq.singleton (S.aliased "bears" (S.cardSetup "Grizzly Bears")), Seat.command = Seq.singleton (S.cardSetup "Tazeem")}
                :| [(stocked S.bob "Panopticon") {Seat.battlefield = Seq.fromList [S.settled "lions" "Savannah Lions", (S.settled "pacifism" "Pacifism") {Placement.attached = Just (Label.MkLabel (Text.pack "lions")), Placement.controller = Just (Label.MkLabel (Text.pack "alice"))}]}]
            )
            S.alice
            S.precombatMain
        walking pid =
          [ S.on S.precombatMain pid (Move.Take (Taking.MkTaking (Text.pack "RollPlanarDie") Choices.none)),
            S.on S.precombatMain pid (Move.Answer (Answer.MkAnswer (Text.pack "RollDie") (Reply.Number 6) False))
          ]
        throughTurn number = do
          now <- State.gets (TurnRegisters.turnNumber . GameState.turn)
          Monad.when (now <= number) (Engine.runStep *> throughTurn number)
        line = Text.pack "Phases in when a player planeswalks"
    away <- S.play s registry setup (S.turn 1 (walking S.alice)) (throughTurn 1)
    back <- S.play s registry setup (S.turn 1 (walking S.alice) <> S.turn 2 (walking S.bob)) (throughTurn 2)
    -- The row The City on the Edge of Forever's token leaves by holding the
    -- phase-in (CR 101.2).
    let held = away {GameState.phasedOut = fmap (\row -> case row of PhasedOut.Until pid _ status -> PhasedOut.Until pid Nothing status; _ -> row) (GameState.phasedOut away)}
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      Spec.assertEqWith
        s
        (seatWords pid <> "each creature waits for a planeswalk, and the Aura riding on one (CR 702.26g) for nothing of its own")
        (List.sort (fmap (\o -> (Wording.cardName o, ObjectView.awaiting o)) (PlayerView.Type.phasedOut (PlayerView.viewFor (Viewpoint.Seat pid) away))))
        [(Text.pack "Grizzly Bears", Just AwaitedEvent.Planeswalked), (Text.pack "Pacifism", Nothing), (Text.pack "Savannah Lions", Just AwaitedEvent.Planeswalked)]
      Spec.assertEqWith s (seatWords pid <> "their sheets") (comebacks pid away) [line, line]
      Spec.assertEqWith s (seatWords pid <> "a phase-in that was held waits for nothing") (comebacks pid held) []
      Spec.assertEqWith s (seatWords pid <> "once bob planeswalks, no sheet says so") (comebacks pid back) []
    Spec.assertEqWith s "the Bears are back" (Foldable.length (permanentsNamed "Grizzly Bears" back)) 1
  Spec.it s "CR 607.2n a card exiled before the game says which cards it was exiled with" $ do
    let exiled = [(S.aliased "bolt" (S.cardSetup "Lightning Bolt")) {Placement.exiledWith = Just (CardName.MkCardName (Text.pack "Arcane Savant"))}, S.aliased "growth" (S.cardSetup "Giant Growth")]
    built <- S.buildBoardOrFail s registry (S.board ((S.playerSetup S.alice) {Seat.exile = Seq.fromList exiled} :| [S.playerSetup S.bob]) S.alice S.precombatMain)
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let view = PlayerView.viewFor (Viewpoint.Seat pid) (Staged.state built)
          held = foldMap SeatView.exile (seatOf S.alice view)
      Spec.assertEqWith s (seatWords pid <> "the Bolt by name, and the Growth by none") (fmap (\o -> (Wording.cardName o, ObjectView.exiledBeforeGame o)) held) [(Text.pack "Lightning Bolt", Just (CardName.MkCardName (Text.pack "Arcane Savant"))), (Text.pack "Giant Growth", Nothing)]
      Spec.assertEqWith s (seatWords pid <> "their sheets") (filter (Text.isPrefixOf (Text.pack "Exiled")) (foldMap (Web.Card.status False Wording.unnamed Map.empty view) held)) [Text.pack "Exiled before the game with cards named Arcane Savant"]
  -- CR 702.75a / 406.3: hideaway's face-down card keeps its link, and the
  -- land names it only as a face-down card to a seat that may not look at it.
  Spec.it s "CR 702.75a a card hidden by Windbrisk Heights links to it, and bob's view of the land names it only as face down" $ do
    heights <- S.printingOf s registry "Windbrisk Heights"
    piker <- S.printingOf s registry "Goblin Piker"
    let stocked = Foldable.foldr (\_ g -> snd (S.addLibraryCard piker S.alice g)) (Setup.emptyGame S.bothPlayers) [1 .. (4 :: Int)]
        (_, staged) = S.addHandCard heights S.alice stocked
        hiding :: Prompt.Prompt r -> r
        hiding p = case p of
          Prompt.ChooseCardFromAmong _ _ _ offered -> NonEmpty.head offered
          _ -> S.playLandAnswer p
        played = S.runPure hiding (primedMain staged) Engine.priorityLoop
        land = Foldable.find ((== Just (S.printingName heights)) . fmap S.nameOf . (\x -> Game.cardOf x played)) (Set.toList (GameState.battlefield played))
    case land of
      Nothing -> Spec.assertFailure s "Windbrisk Heights should be on the battlefield"
      Just landId -> do
        let hidden pid = foldMap SeatView.exile (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat pid) played))
            sheet pid = foldMap (Web.Card.status False Wording.unnamed Map.empty (PlayerView.viewFor (Viewpoint.Seat pid) played)) (Foldable.find ((== landId) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat pid) played)))
        Spec.assertEqWith s "bob sees a face-down card" (fmap ObjectView.characteristics (hidden S.bob)) [Nothing]
        Spec.assertEqWith s "and its link to the land" (fmap ObjectView.links (hidden S.bob)) [Seq.singleton (ObjectLink.ExiledWith landId)]
        Spec.assertBool s (Foldable.elem (Text.pack "Exiled with it: a face-down card") (sheet S.bob)) ("bob's sheet of the land: " <> show (sheet S.bob))
        Spec.assertBool s (Foldable.elem (Text.pack "Exiled with it: a face-down card (Goblin Piker)") (sheet S.alice)) ("alice's, who looked: " <> show (sheet S.alice))
  -- CR 702.55b: Blind Hunter haunting a creature links to it until it dies;
  -- the haunting row outlives it on purpose, the link does not (CR 400.7).
  Spec.it s "CR 702.55b a card haunting a creature links to it until the creature leaves" $ do
    hunter <- S.printingOf s registry "Blind Hunter"
    giant <- S.printingOf s registry "Hill Giant"
    let (victim, g1) = S.addPermanent giant S.bob (Setup.emptyGame S.bothPlayers)
        (card, g2) = S.addExiledCard hunter S.alice g1
        gs = g2 {GameState.links = (GameState.links g2) {Links.haunting = Map.singleton card victim}}
    linkedBoth s gs card (ObjectLink.Haunts victim) "Haunts Hill Giant" "Haunted by Blind Hunter"
    Spec.assertEqWith s "once the Giant dies, the Hunter links to nothing" (linksOf S.bob (destroying victim gs) card) []
  -- CR 702.99c: Last Thoughts stays encoded while it is exiled and the
  -- creature on the battlefield.
  Spec.it s "CR 702.99b a card encoded on a creature links to it until the creature leaves" $ do
    thoughts <- S.printingOf s registry "Last Thoughts"
    giant <- S.printingOf s registry "Hill Giant"
    let (bearer, g1) = S.addPermanent giant S.alice (Setup.emptyGame S.bothPlayers)
        (card, g2) = S.addExiledCard thoughts S.alice g1
        gs = g2 {GameState.links = (GameState.links g2) {Links.encoded = Map.singleton card bearer}}
    linkedBoth s gs card (ObjectLink.EncodedOn bearer) "Encoded on Hill Giant" "Encoded on it: Last Thoughts"
    Spec.assertEqWith s "CR 702.99c once the Giant leaves, Last Thoughts links to nothing" (linksOf S.bob (destroying bearer gs) card) []
  -- Immersturm Battlefield's 2024-11-08 ruling.
  Spec.it s "a hosted creature links to its Realm until the Realm leaves" $ do
    battlefield <- S.printingOf s registry "Immersturm Battlefield"
    giant <- S.printingOf s registry "Hill Giant"
    let (realm, g1) = S.addPermanent battlefield S.alice (Setup.emptyGame S.bothPlayers)
        (guest, g2) = S.addPermanent giant S.bob g1
        gs = g2 {GameState.links = (GameState.links g2) {Links.hostedAt = Map.singleton guest realm}}
    linkedBoth s gs guest (ObjectLink.HostedAt realm) "Hosted at Immersturm Battlefield" "Hosted at it: Hill Giant"
    Spec.assertEqWith s "once the Realm leaves, the Giant links to nothing" (linksOf S.bob (destroying realm gs) guest) []
  -- Ferris Wheel: what it has phased out, and what it is waiting for.
  Spec.it s "CR 610.4 a creature on a Ferris Wheel links to it and waits for a roll to visit" $ do
    attraction <- S.printingOf s registry "Ferris Wheel"
    giant <- S.printingOf s registry "Hill Giant"
    let (wheel, g1) = S.addPermanent attraction S.alice (Setup.emptyGame S.bothPlayers)
        (rider, g2) = S.addPermanent giant S.bob g1
        gs = g2 {GameState.links = (GameState.links g2) {Links.phasedOutWith = Map.singleton rider (Set.singleton wheel)}}
        watch = RollWatch.MkRollWatch {RollWatch.controller = S.alice, RollWatch.roll = RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.AtMost, RollTrigger.result = RolledNumber.Stated 3, RollTrigger.roll = RollKind.ToVisit, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.FinalResult, RollTrigger.nth = Nothing}, RollWatch.due = Nothing}
        riding = Phasing.phaseOutSet S.alice (Just (ReturnEnding.DieRolled watch)) Nothing (Set.singleton rider) gs
    linkedBoth s gs rider (ObjectLink.PhasedOutWith wheel) "Has been phased out with Ferris Wheel" "Has phased out: Hill Giant"
    Spec.assertEqWith s "its sheet says what phases it in" (comebacks S.bob riding) [Text.pack "Phases in when Player 1 rolls a 3 or less to visit their Attractions"]
  -- CR 702.95b: each paired creature carries the pairing, so neither sheet
  -- words it twice.
  Spec.it s "CR 702.95b paired creatures link to each other, each sheet naming the other once" $ do
    wolfir <- S.printingOf s registry "Wolfir Silverheart"
    giant <- S.printingOf s registry "Hill Giant"
    let (w, g1) = S.addPermanent wolfir S.alice (Setup.emptyGame S.bothPlayers)
        (g, g2) = S.addPermanent giant S.alice g1
        pair partner = Map.adjust (\o -> o {Object.paired = Just (Pairing.MkPairing partner S.alice CardType.Creature)})
        gs = g2 {GameState.objects = pair g w (pair w g (GameState.objects g2))}
        sheet oid = foldMap (Web.Card.status False Wording.unnamed Map.empty (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)) (Map.lookup oid (Wording.objects (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)))
        pairings oid = filter (Text.isPrefixOf (Text.pack "Paired")) (sheet oid)
    linkedBoth s gs w (ObjectLink.PairedWith g) "Paired with Hill Giant" "Paired with Wolfir Silverheart"
    Spec.assertEqWith s "the Giant links back" (linksOf S.bob gs g) [ObjectLink.PairedWith w]
    Spec.assertEqWith s "each sheet words the pairing once" (fmap pairings [w, g]) [[Text.pack "Paired with Hill Giant"], [Text.pack "Paired with Wolfir Silverheart"]]
    Spec.assertEqWith s "CR 702.95e once the Giant leaves, the Silverheart links to nothing" (linksOf S.bob (destroying g gs) w) []
  -- Problematic Volcano: a creature links to the permanent it is beside, until
  -- that leaves (CR 400.7).
  Spec.it s "a creature put to one side of a permanent links to it while it stays" $ do
    volcano <- S.printingOf s registry "Problematic Volcano"
    giant <- S.printingOf s registry "Hill Giant"
    let (v, g1) = S.addPermanent volcano S.alice (Setup.emptyGame S.bothPlayers)
        (g, g2) = S.addPermanent giant S.bob g1
        putTo side = g2 {GameState.objects = Map.adjust (\o -> o {Object.sides = Map.singleton v side}) g (GameState.objects g2)}
    linkedBoth s (putTo SeatSide.Leftward) g (ObjectLink.SideOf SeatSide.Leftward v) "To the left of Problematic Volcano" "To its left: Hill Giant"
    linkedBoth s (putTo SeatSide.Rightward) g (ObjectLink.SideOf SeatSide.Rightward v) "To the right of Problematic Volcano" "To its right: Hill Giant"
    Spec.assertEqWith s "once the Volcano leaves, the Giant links to nothing" (linksOf S.bob (destroying v (putTo SeatSide.Leftward)) g) []
  -- CR 723.3c: the prepared copy links to its permanent while that stays
  -- prepared.
  Spec.it s "CR 723.3c a prepared copy links to its permanent while the permanent is prepared" $ do
    eater <- S.printingOf s registry "Adventurous Eater"
    let (permanent, g1) = S.addPermanent eater S.alice (Setup.emptyGame S.bothPlayers)
        (copy, g2) = S.addExiledCard eater S.alice g1
        prepared = Map.adjust (\o -> o {Object.designations = Set.insert Designation.Prepared (Object.designations o)}) permanent
        gs = g2 {GameState.objects = prepared (Map.adjust (\o -> o {Object.exiledCopy = Just (ExiledCopy.PreparedFor permanent)}) copy (GameState.objects g2))}
        unprepared = gs {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.delete Designation.Prepared (Object.designations o)}) permanent (GameState.objects gs)}
    linkedBoth s gs copy (ObjectLink.PreparedCopyOf permanent) "Prepared copy of Adventurous Eater" "Its prepared copy: Adventurous Eater"
    Spec.assertEqWith s "once the Eater is no longer prepared, the copy links to nothing" (linksOf S.bob unprepared copy) []
  -- CR 607.1d: Tibalt's emblem, which it gets as it enters, links to the
  -- permanent that made it, and not once that has left (CR 400.7).
  Spec.it s "CR 607.1d an emblem links to the object that created it while that object stays" $ do
    valki <- S.printingOf s registry "Valki, God of Lies"
    let (tibalt, g1) = S.addPermanent valki S.alice (Setup.emptyGame S.bothPlayers)
        emblemCards = do
          face <- Foldable.toList (Card.faces (Printing.card valki))
          effect <- CardSpec.cardAuthoredEffects face
          case effect of
            Effect.CreateEmblem (CreateEmblem.MkCreateEmblem card _) -> [card]
            _ -> []
    case emblemCards of
      [card] -> do
        let g2 = S.runPure S.identityAnswer g1 (Mint.createEmblem S.alice card)
            minted = Foldable.find (\oid -> Game.zoneOf oid g2 == Just Zone.Command) (Map.keys (GameState.objects g2))
        case minted of
          Nothing -> Spec.assertFailure s "the emblem should be minted"
          Just emblem -> do
            let gs = g2 {GameState.objects = Map.adjust (\o -> o {Object.creator = Just tibalt}) emblem (GameState.objects g2)}
            linkedBoth s gs emblem (ObjectLink.CreatedBy tibalt) "Created by Valki, God of Lies" "Created by it: Tibalt, Cosmic Impostor Emblem"
            Spec.assertEqWith s "once Tibalt leaves, the emblem links to nothing" (linksOf S.bob (destroying tibalt gs) emblem) []
      _ -> Spec.assertFailure s ("Tibalt should create one emblem: " <> show (Foldable.length emblemCards))
  -- CR 201.5a: Gutter Grime's Ooze names the Grime that made it, in its own
  -- text, which the link reads.
  Spec.it s "CR 201.5a Gutter Grime's Ooze links to the Grime that created it while the Grime stays" $ do
    grime <- S.printingOf s registry "Gutter Grime"
    giant <- S.printingOf s registry "Hill Giant"
    let (grimeId, g1) = S.addPermanent grime S.alice (Setup.emptyGame S.bothPlayers)
        (victim, g2) = S.addPermanent giant S.alice g1
        gs = S.runPure S.identityAnswer (S.runPure S.identityAnswer (primedMain g2) (Event.destroy Settle.none Regenerability.Regenerable [victim])) Engine.priorityLoop
    case S.tokensOf gs of
      [ooze] -> do
        linkedBoth s gs ooze (ObjectLink.CreatedBy grimeId) "Created by Gutter Grime" "Created by it: Ooze Token"
        Spec.assertEqWith s "once the Grime leaves, the Ooze links to nothing" (linksOf S.bob (destroying grimeId gs) ooze) []
      tokens -> Spec.assertFailure s ("one Ooze should be made: " <> show tokens)
  -- CR 611.2: alice's Act of Treason takes bob's Goblin Piker: control in layer
  -- 2 and haste in layer 6, one source.
  Spec.it s "CR 611.2 a creature Act of Treason took says so to both seats until end of turn" $ do
    mountain <- S.printingOf s registry "Mountain"
    treason <- S.printingOf s registry "Act of Treason"
    piker <- S.printingOf s registry "Goblin Piker"
    let (victim, placed) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        (spell, staged) = S.addHandCard treason S.alice (S.landsFor mountain S.alice 3 placed)
        gs = resolvingAt victim staged spell
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      Spec.assertEqWith s (seatWords pid <> "the sheet") (affectedLines pid gs victim) [Text.pack "Affected by Act of Treason: control, abilities (until end of turn)"]
      Spec.assertEqWith s (seatWords pid <> "the entry") (fmap (\entry -> (AffectedBy.name entry, AffectedBy.layers entry, AffectedBy.expiry entry)) (affectedOf pid gs victim)) [(Just (S.printingName treason), Set.fromList [Layer.Control, Layer.Ability], Just Expiry.AtCleanup)]
      Spec.assertEqWith s (seatWords pid <> "CR 514.2 gone after cleanup") (affectedLines pid (cleanedUp gs) victim) []
  -- CR 113.7a: each Growth is off the stack under an id naming nothing (CR
  -- 400.7), and two are two sources.
  Spec.it s "CR 113.7a two Giant Growths that have left the stack are still named, a line each" $ do
    forest <- S.printingOf s registry "Forest"
    growth <- S.printingOf s registry "Giant Growth"
    piker <- S.printingOf s registry "Goblin Piker"
    let (target, placed) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (first, one) = S.addHandCard growth S.alice (S.landsFor forest S.alice 2 placed)
        (second, two) = S.addHandCard growth S.alice one
        gs = resolvingAt target (resolvingAt target two first) second
        line = Text.pack "Affected by Giant Growth: power and toughness (until end of turn)"
    Spec.assertEqWith s "bob's sheet" (affectedLines S.bob gs target) [line, line]
    Spec.assertBool s (Foldable.all (Foldable.all (\source -> Maybe.isNothing (Game.lookupObject source gs)) . AffectedBy.source) (affectedOf S.bob gs target)) "no source is still in the game"
  -- CR 611.3a, on a creature with a +1/+1 counter, which is no line of its own.
  Spec.it s "CR 611.3 Glorious Anthem affects its controller's creature while it stays, and not the opponent's" $ do
    anthem <- S.printingOf s registry "Glorious Anthem"
    piker <- S.printingOf s registry "Goblin Piker"
    let (mine, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (theirs, g2) = S.addPermanent piker S.bob g1
        (source, g3) = S.addPermanent anthem S.alice g2
        gs = S.addCounter CounterKind.PlusOnePlusOne 1 mine g3
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      Spec.assertEqWith s (seatWords pid <> "alice's creature") (affectedLines pid gs mine) [Text.pack "Affected by Glorious Anthem: power and toughness"]
      Spec.assertEqWith s (seatWords pid <> "bob's") (affectedLines pid gs theirs) []
      Spec.assertEqWith s (seatWords pid <> "once the Anthem leaves") (affectedLines pid (destroying source gs) mine) []
  -- CR 613.7: the Anthem's timestamp precedes that of the ability of the older
  -- Dragon Hatchling.
  Spec.it s "CR 613.7 what affects a creature is listed oldest effect first" $ do
    mountain <- S.printingOf s registry "Mountain"
    forest <- S.printingOf s registry "Forest"
    growth <- S.printingOf s registry "Giant Growth"
    anthem <- S.printingOf s registry "Glorious Anthem"
    hatchling <- S.printingOf s registry "Dragon Hatchling"
    card <- S.cardOf s registry "Dragon Hatchling"
    ability <- maybe (Spec.assertFailure s "Dragon Hatchling has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (dragon, placed) = S.addPermanent hatchling S.alice (S.landsFor mountain S.alice 1 (S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers)))
        (held, dealt) = S.addHandCard growth S.alice (snd (S.addPermanent anthem S.alice placed))
        breathed = S.runPure S.identityAnswer (primedMain dealt) (Activate.activateAbility S.alice dragon ability >> Engine.Stack.resolveTop)
        gs = resolvingAt dragon breathed held
    Spec.assertEqWith s "the names" (fmap (fmap CardName.unwrap . AffectedBy.name) (affectedOf S.alice gs dragon)) (fmap (Just . Text.pack) ["Glorious Anthem", "Dragon Hatchling", "Giant Growth"])
  -- CR 611.2: {R} twice is one source and duration, so one line; its flying is
  -- its own text.
  Spec.it s "CR 611.2 Dragon Hatchling's resolved ability affects it, its printed flying not" $ do
    mountain <- S.printingOf s registry "Mountain"
    hatchling <- S.printingOf s registry "Dragon Hatchling"
    card <- S.cardOf s registry "Dragon Hatchling"
    ability <- maybe (Spec.assertFailure s "Dragon Hatchling has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (dragon, placed) = S.addPermanent hatchling S.alice (S.landsFor mountain S.alice 2 (Setup.emptyGame S.bothPlayers))
        breathe g = S.runPure S.identityAnswer g (Activate.activateAbility S.alice dragon ability >> Engine.Stack.resolveTop)
    Spec.assertEqWith s "before" (affectedLines S.bob placed dragon) []
    Spec.assertEqWith s "after one" (affectedLines S.bob (breathe (primedMain placed)) dragon) [Text.pack "Affected by its own ability: power and toughness (until end of turn)"]
    Spec.assertEqWith s "after two" (affectedLines S.bob (breathe (breathe (primedMain placed))) dragon) [Text.pack "Affected by its own ability: power and toughness (until end of turn)"]
  Spec.it s "CR 611.3 Kird Ape's own static ability is not listed on it" $ do
    ape <- S.printingOf s registry "Kird Ape"
    forest <- S.printingOf s registry "Forest"
    let (oid, gs) = S.addPermanent ape S.alice (S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers))
    Spec.assertEqWith s "the Forest's bonus applies" (Projection.powerOf oid gs) (Just 2)
    Spec.assertEqWith s "no line" (affectedLines S.alice gs oid) []
  -- Control Magic's own line is "Attached to", on the Aura.
  Spec.it s "CR 303.4 a creature under an attached Control Magic has no line for it" $ do
    magic <- S.printingOf s registry "Control Magic"
    piker <- S.printingOf s registry "Goblin Piker"
    let (host, g1) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        (aura, g2) = S.addPermanent magic S.alice g1
        gs = S.attach aura host g2
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
    Spec.assertEqWith s "alice controls it" (Projection.View.controllerOf host gs) (Just S.alice)
    Spec.assertEqWith s "no line" (affectedLines S.bob gs host) []
    Spec.assertBool s (Foldable.elem (Text.pack "Attached to Goblin Piker") (foldMap (Web.Card.status False Wording.unnamed Map.empty view) (Map.lookup aura (Wording.objects view)))) "the Aura says what it is attached to"
  -- CR 613.1a: Mirrorweave aimed at Hill Giant copies it onto the Piker alone.
  Spec.it s "CR 613.1a a creature Mirrorweave made a copy says so, and the one copied not" $ do
    plains <- S.printingOf s registry "Plains"
    weave <- S.printingOf s registry "Mirrorweave"
    giant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    let (original, g1) = S.addPermanent giant S.bob (Setup.emptyGame S.bothPlayers)
        (copy, g2) = S.addPermanent piker S.bob g1
        (spell, staged) = S.addHandCard weave S.alice (S.landsFor plains S.alice 4 g2)
        gs = resolvingAt original staged spell
    Spec.assertEqWith s "the copy" (affectedLines S.bob gs copy) [Text.pack "Affected by Mirrorweave: copy (until end of turn)"]
    Spec.assertEqWith s "the original" (affectedLines S.bob gs original) []
    Spec.assertEqWith s "CR 514.2 gone after cleanup" (affectedLines S.bob (cleanedUp gs) copy) []
  -- CR 707.2c: an attached Metamorphic Alteration's copy is that Aura's static
  -- ability.
  Spec.it s "CR 303.4 a creature an attached Metamorphic Alteration made a copy has no line for it" $ do
    island <- S.printingOf s registry "Island"
    alteration <- S.printingOf s registry "Metamorphic Alteration"
    giant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    let (_, g1) = S.addPermanent giant S.bob (Setup.emptyGame S.bothPlayers)
        (host, g2) = S.addPermanent piker S.bob g1
        (spell, staged) = S.addHandCard alteration S.alice (S.landsFor island S.alice 2 g2)
        gs = resolvingAt host staged spell
    Spec.assertEqWith s "it is a Giant" (Projection.namesOf host gs) (Set.singleton (S.printingName giant))
    Spec.assertEqWith s "no line" (affectedLines S.bob gs host) []
  -- CR 611.2c: Titania's Song's effect continues, stored, once it leaves.
  Spec.it s "CR 611.2c Titania's Song affects an artifact, and until end of turn once it has left" $ do
    song <- S.printingOf s registry "Titania's Song"
    claw <- S.printingOf s registry "Dragon's Claw"
    let (artifact, g1) = S.addPermanent claw S.bob (Setup.emptyGame S.bothPlayers)
        (source, gs) = S.addPermanent song S.alice g1
    Spec.assertEqWith s "while it stays" (affectedLines S.bob gs artifact) [Text.pack "Affected by Titania's Song: type, abilities, power and toughness"]
    Spec.assertEqWith s "once it has left" (affectedLines S.bob (destroying source gs) artifact) [Text.pack "Affected by Titania's Song: type, abilities, power and toughness (until end of turn)"]
  -- CR 406.3a: Painter's Servant colours every card, a line on alice's hand to
  -- her and none on her card exiled face down, to either seat.
  Spec.it s "CR 400.2 / 406.3 a card a seat can't see lists nothing that affects it" $ do
    servant <- S.printingOf s registry "Painter's Servant"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (spell, g1) = S.addHandCard servant S.alice (S.landsFor mountain S.alice 2 (Setup.emptyGame S.bothPlayers))
        (held, g2) = S.addHandCard piker S.alice g1
        (exiled, g3) = S.addObjectIn Zone.Exile piker S.alice g2
        hidden = g3 {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True}) exiled (GameState.objects g3)}
        gs = S.runPure S.identityAnswer (primedMain hidden) (S.cast S.alice spell >> Engine.priorityLoop)
        colored = [Text.pack "Affected by Painter's Servant: color"]
    Spec.assertEqWith s "alice's hand, to her" (affectedLines S.alice gs held) colored
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      Spec.assertBool s (Map.member exiled (Wording.objects (PlayerView.viewFor (Viewpoint.Seat pid) gs))) (seatWords pid <> "the exiled card is in view")
      Spec.assertEqWith s (seatWords pid <> "it lists nothing") (affectedOf pid gs exiled) []
  -- CR 708.2 / 708.5: Infantry Veteran, face down since its ability resolved,
  -- names itself only to the seat that may look at it.
  Spec.it s "CR 708.5 a face-down source is named only to its controller" $ do
    veteran <- S.printingOf s registry "Infantry Veteran"
    card <- S.cardOf s registry "Infantry Veteran"
    piker <- S.printingOf s registry "Goblin Piker"
    ability <- maybe (Spec.assertFailure s "Infantry Veteran has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (board, attackers, _) = S.combatBoardOf [piker] []
        (source, attacked) = S.addPermanent veteran S.alice (S.runPure S.aggressiveAnswer board (Engine.Combat.declareAttackers S.manaPerformer S.alice))
    case attackers of
      [attacker] -> do
        let pumped = S.runPure (aimedAt ((== Just attacker) . Recipient.objectOf)) attacked (Activate.activateAbility S.alice source ability >> Engine.Stack.resolveTop)
            turned = Game.turnFacing (Facing.FaceDown (FaceDownState.defaultFor FaceDownReason.Manifested)) source pumped
            line = (<> ": power and toughness (until end of turn)") . ("Affected by " <>)
        Foldable.for_ [S.alice, S.bob] $ \pid ->
          Spec.assertEqWith s (seatWords pid <> "face up") (affectedLines pid pumped attacker) [Text.pack (line "Infantry Veteran")]
        Spec.assertEqWith s "bob's, face down" (affectedLines S.bob turned attacker) [Text.pack (line "a face-down card")]
        Spec.assertEqWith s "alice's, face down" (affectedLines S.alice turned attacker) [Text.pack (line "a face-down card (Infantry Veteran)")]
        Spec.assertEqWith s "bob's view names nothing" (fmap AffectedBy.name (affectedOf S.bob turned attacker)) [Nothing]
      _ -> Spec.assertFailure s "one creature should attack"
  -- CR 509.1b / 613.11: Stun's row names the one creature.
  Spec.it s "CR 509.1b a creature Stun named can't block, its twin unmarked, until end of turn" $ do
    mountain <- S.printingOf s registry "Mountain"
    stun <- S.printingOf s registry "Stun"
    piker <- S.printingOf s registry "Goblin Piker"
    let (target, g1) = S.addPermanent piker S.bob (S.landsFor mountain S.alice 2 (Setup.emptyGame S.bothPlayers))
        (twin, g2) = S.addPermanent piker S.bob g1
        (spell, placed) = S.addHandCard stun S.alice g2
        gs = resolvingAt target placed spell
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      Spec.assertEqWith s (seatWords pid <> "the target") (affectedLines pid gs target) [Text.pack "Affected by Stun: can't block (until end of turn)"]
      Spec.assertEqWith s (seatWords pid <> "its twin") (affectedLines pid gs twin) []
      Spec.assertEqWith s (seatWords pid <> "CR 514.2 gone after cleanup") (affectedLines pid (cleanedUp gs) target) []
  Spec.it s "CR 508.1c a creature Netter en-Dal named can't attack" $ do
    (_, target, twin, gs) <- activatedAt s registry "Netter en-Dal" "Plains" 0
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) [Text.pack "Affected by Netter en-Dal: can't attack (until end of turn)"]
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "CR 514.2 gone after cleanup" (affectedLines S.bob (cleanedUp gs) target) []
  Spec.it s "CR 508.1d a creature Alluring Siren named must attack her controller, said to each seat" $ do
    (_, target, twin, gs) <- activatedAt s registry "Alluring Siren" "Island" 0
    Spec.assertEqWith s "alice's" (affectedLines S.alice gs target) [Text.pack "Affected by Alluring Siren: must attack you (until end of turn)"]
    Spec.assertEqWith s "bob's" (affectedLines S.bob gs target) [Text.pack "Affected by Alluring Siren: must attack Player 1 (until end of turn)"]
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "CR 514.2 gone after cleanup" (affectedLines S.bob (cleanedUp gs) target) []
  Spec.it s "CR 509.1c a creature Courtly Provocateur named must block, whichever attacker" $ do
    (_, target, twin, gs) <- activatedAt s registry "Courtly Provocateur" "Island" 1
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) [Text.pack "Affected by Courtly Provocateur: must block (until end of turn)"]
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "CR 514.2 gone after cleanup" (affectedLines S.bob (cleanedUp gs) target) []
  -- CR 400.7: once either creature leaves, nothing is asked of the other.
  Spec.it s "CR 509.1c Burning-Tree Bloodscale and the creature that must block it each say so while both stay" $ do
    (scale, target, twin, gs) <- activatedAt s registry "Burning-Tree Bloodscale" "Forest" 1
    Spec.assertEqWith s "the blocker" (affectedLines S.bob gs target) [Text.pack "Affected by Burning-Tree Bloodscale: must block Burning-Tree Bloodscale (until end of turn)"]
    Spec.assertEqWith s "the attacker" (affectedLines S.bob gs scale) [Text.pack "Affected by its own ability: must be blocked by Goblin Piker (until end of turn)"]
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "the blocker, the attacker gone" (affectedLines S.bob (destroying scale gs) target) []
    Spec.assertEqWith s "the attacker, the blocker gone" (affectedLines S.bob (destroying target gs) scale) []
    Spec.assertEqWith s "CR 514.2 gone after cleanup" (affectedLines S.bob (cleanedUp gs) target) []
  -- CR 611.2c: the blockers are a class, so only the attacker is named.
  Spec.it s "CR 509.1c a creature Bloodscent named must be blocked, and nothing is said of its blockers" $ do
    forest <- S.printingOf s registry "Forest"
    scent <- S.printingOf s registry "Bloodscent"
    piker <- S.printingOf s registry "Goblin Piker"
    let (target, g1) = S.addPermanent piker S.alice (S.landsFor forest S.alice 4 (Setup.emptyGame S.bothPlayers))
        (blocker, g2) = S.addPermanent piker S.bob g1
        (spell, placed) = S.addHandCard scent S.alice g2
        gs = resolvingAt target placed spell
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) [Text.pack "Affected by Bloodscent: must be blocked (until end of turn)"]
    Spec.assertEqWith s "a blocker" (affectedLines S.bob gs blocker) []
  -- CR 502.3: Sleep's row waits for bob's untap step.
  Spec.it s "CR 611.2a a creature Sleep named says when it won't untap before that step comes" $ do
    island <- S.printingOf s registry "Island"
    sleep <- S.printingOf s registry "Sleep"
    piker <- S.printingOf s registry "Goblin Piker"
    let (target, g1) = S.addPermanent piker S.bob (S.landsFor island S.alice 4 (Setup.emptyGame S.bothPlayers))
        (mine, g2) = S.addPermanent piker S.alice g1
        (spell, placed) = S.addHandCard sleep S.alice g2
        gs = S.runPure (aimedAt (== Recipient.ToPlayer S.bob)) (primedMain placed) (S.cast S.alice spell >> Engine.priorityLoop)
    Spec.assertEqWith s "bob's creature, to him" (affectedLines S.bob gs target) [Text.pack "Affected by Sleep: doesn't untap (during your next untap step)"]
    Spec.assertEqWith s "alice's" (affectedLines S.bob gs mine) []
  Spec.it s "CR 508.1c a creature Promise of Loyalty spared can't attack its caster or their planeswalkers" $ do
    plains <- S.printingOf s registry "Plains"
    promise <- S.printingOf s registry "Promise of Loyalty"
    piker <- S.printingOf s registry "Goblin Piker"
    let (spared, g1) = S.addPermanent piker S.bob (S.landsFor plains S.alice 5 (Setup.emptyGame S.bothPlayers))
        (spell, placed) = S.addHandCard promise S.alice g1
        gs = S.runPure S.identityAnswer (primedMain placed) (S.cast S.alice spell >> Engine.priorityLoop)
    Spec.assertEqWith s "alice's" (affectedLines S.alice gs spared) [Text.pack "Affected by Promise of Loyalty: can't attack you or your planeswalkers (for as long as its condition holds)"]
    Spec.assertEqWith s "bob's" (affectedLines S.bob gs spared) [Text.pack "Affected by Promise of Loyalty: can't attack Player 1 or Player 1's planeswalkers (for as long as its condition holds)"]
  -- CR 603.7c: the entry is on "it", the returned creature.
  Spec.it s "CR 603.7 a creature Balduvian Atrocity returned says a delayed trigger waits on it, until it triggers" $ do
    swamp <- S.printingOf s registry "Swamp"
    mountain <- S.printingOf s registry "Mountain"
    atrocity <- S.printingOf s registry "Balduvian Atrocity"
    piker <- S.printingOf s registry "Goblin Piker"
    let (_, g1) = S.addObjectIn Zone.Graveyard piker S.alice (S.landsFor mountain S.alice 1 (S.landsFor swamp S.alice 3 (Setup.emptyGame S.bothPlayers)))
        (spell, placed) = S.addHandCard atrocity S.alice g1
        gs = S.runPure kicking (primedMain placed) (S.cast S.alice spell >> Engine.priorityLoop)
    returned <- permanentNamed s gs "Goblin Piker"
    source <- permanentNamed s gs "Balduvian Atrocity"
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      Spec.assertEqWith s (seatWords pid <> "the creature") (delayedLines pid gs returned) [Text.pack "Delayed trigger from Balduvian Atrocity (at the next end step)"]
      Spec.assertEqWith s (seatWords pid <> "the Atrocity") (delayedLines pid gs source) []
    Spec.assertEqWith s "once it triggers" (delayedLines S.alice (atEndStep gs) returned) []
    -- The same row waiting for nothing, as one is while its creator resolves.
    let reflexive row = row {DelayedTrigger.ability = (DelayedTrigger.ability row) {TriggeredAbility.condition = TriggerCondition.Reflexive}}
        stored = GameState.stored gs
        doctored = gs {GameState.stored = stored {StoredEffects.delayedTriggers = fmap reflexive (StoredEffects.delayedTriggers stored)}}
    Spec.assertEqWith s "CR 603.12 a reflexive one" (delayedLines S.alice doctored returned) []
  Spec.it s "CR 603.7 both of Salt Road Skirmish's Warriors have the line, and no other permanent" $ do
    swamp <- S.printingOf s registry "Swamp"
    skirmish <- S.printingOf s registry "Salt Road Skirmish"
    piker <- S.printingOf s registry "Goblin Piker"
    let (victim, g1) = S.addPermanent piker S.bob (S.landsFor swamp S.alice 4 (Setup.emptyGame S.bothPlayers))
        (_, g2) = S.addPermanent piker S.alice g1
        (spell, placed) = S.addHandCard skirmish S.alice g2
        gs = resolvingAt victim placed spell
        board = PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)
        waited = filter (not . Foldable.null . delayedLines S.bob gs . ObjectView.object) board
    Spec.assertEqWith s "the Warriors" (fmap (delayedLines S.bob gs . ObjectView.object) waited) (replicate 2 [Text.pack "Delayed trigger from Salt Road Skirmish (at the next end step)"])
    Spec.assertBool s (Foldable.all (Wording.isA CardType.Creature) waited && Foldable.length board == 7) "beside four lands and a Piker"
  -- CR 109.5: "your next end step" is alice's, though the creature was bob's.
  Spec.it s "CR 603.7 a creature Come Back Wrong returned says whose end step it waits for" $ do
    swamp <- S.printingOf s registry "Swamp"
    wrong <- S.printingOf s registry "Come Back Wrong"
    piker <- S.printingOf s registry "Goblin Piker"
    let (victim, g1) = S.addPermanent piker S.bob (S.landsFor swamp S.alice 3 (Setup.emptyGame S.bothPlayers))
        (spell, placed) = S.addHandCard wrong S.alice g1
        gs = resolvingAt victim placed spell
    returned <- permanentNamed s gs "Goblin Piker"
    Spec.assertEqWith s "alice's" (delayedLines S.alice gs returned) [Text.pack "Delayed trigger from Come Back Wrong (at your next end step)"]
    Spec.assertEqWith s "bob's" (delayedLines S.bob gs returned) [Text.pack "Delayed trigger from Come Back Wrong (at Player 1's next end step)"]
  Spec.it s "CR 603.7 a creature Graceful Reprieve named says a delayed trigger waits, for no step" $ do
    plains <- S.printingOf s registry "Plains"
    reprieve <- S.printingOf s registry "Graceful Reprieve"
    piker <- S.printingOf s registry "Goblin Piker"
    let (target, g1) = S.addPermanent piker S.bob (S.landsFor plains S.alice 2 (Setup.emptyGame S.bothPlayers))
        (twin, g2) = S.addPermanent piker S.bob g1
        (spell, placed) = S.addHandCard reprieve S.alice g2
        gs = resolvingAt target placed spell
    Spec.assertEqWith s "the target" (delayedLines S.bob gs target) [Text.pack "Delayed trigger from Graceful Reprieve"]
    Spec.assertEqWith s "its twin" (delayedLines S.bob gs twin) []
  -- "The end step on your next turn" is not the next end step.
  Spec.it s "CR 603.7 Kav Landseeker's Lander says a delayed trigger waits, not that the next end step is it" $ do
    mountain <- S.printingOf s registry "Mountain"
    kav <- S.printingOf s registry "Kav Landseeker"
    let (spell, placed) = S.addHandCard kav S.alice (S.landsFor mountain S.alice 4 (Setup.emptyGame S.bothPlayers))
        gs = S.runPure S.identityAnswer (primedMain placed) (S.cast S.alice spell >> Engine.priorityLoop)
    lander <- permanentNamed s gs "Lander Token"
    Spec.assertEqWith s "the Lander" (delayedLines S.alice gs lander) [Text.pack "Delayed trigger from Kav Landseeker"]
  -- CR 406.3: Necropotence's card is exiled face down, and nobody may look.
  Spec.it s "CR 406.3 a card exiled face down lists no delayed trigger waiting on it, to either seat" $ do
    island <- S.printingOf s registry "Island"
    necropotence <- S.printingOf s registry "Necropotence"
    card <- S.cardOf s registry "Necropotence"
    ability <- maybe (Spec.assertFailure s "Necropotence has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (source, g1) = S.addPermanent necropotence S.alice (Setup.emptyGame S.bothPlayers)
        (_, placed) = S.addObjectIn Zone.Library island S.alice g1
        gs = S.runPure S.identityAnswer (primedMain placed) (Activate.activateAbility S.alice source ability >> Engine.Stack.resolveTop)
    Spec.assertEqWith s "an ability waits" (Foldable.length (StoredEffects.delayedTriggers (GameState.stored gs))) 1
    case Set.toList (GameState.exile gs) of
      [exiled] -> Foldable.for_ [S.alice, S.bob] $ \pid -> do
        Spec.assertBool s (Map.member exiled (Wording.objects (PlayerView.viewFor (Viewpoint.Seat pid) gs))) (seatWords pid <> "the card is in view")
        Spec.assertEqWith s (seatWords pid <> "no line") (delayedLines pid gs exiled) []
      _ -> Spec.assertFailure s "one card should be exiled"
  Spec.it s "CR 614.1 a creature Magma Spray named says its move to a graveyard is replaced, until cleanup" $ do
    (target, twin, gs) <- sprayed s registry "Magma Spray" "Mountain" "Hill Giant"
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) [Text.pack "Affected by Magma Spray: its move to a graveyard is replaced (until end of turn)"]
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "CR 514.2 gone after cleanup" (affectedLines S.bob (cleanedUp gs) target) []
  Spec.it s "CR 615.1 a creature Mending Hands named says damage to it is prevented, until the shield is used up" $ do
    (target, twin, gs) <- sprayed s registry "Mending Hands" "Plains" "Hill Giant"
    let hurt n = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none [Event.damageEvent gs DamageKind.Noncombat Nothing twin (Recipient.ToCreature target) n])
        line = [Text.pack "Affected by Mending Hands: damage to it is replaced or prevented (until end of turn)"]
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) line
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "one of four prevented" (affectedLines S.bob (hurt 1) target) line
    Spec.assertEqWith s "all four" (affectedLines S.bob (hurt 4) target) []
  Spec.it s "CR 701.19a a creature Yavimaya Hollow regenerates says its destruction is replaced, once" $ do
    (hollow, target, twin, gs) <- activatedAt s registry "Yavimaya Hollow" "Forest" 1
    let saved = destroying target gs
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) [Text.pack "Affected by Yavimaya Hollow: its destruction is replaced (until end of turn)"]
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "the Hollow" (affectedLines S.bob gs hollow) []
    Spec.assertBool s (Set.member target (GameState.battlefield saved)) "it regenerated"
    Spec.assertEqWith s "the shield used up" (affectedLines S.bob saved target) []
  Spec.it s "CR 614.1a a Plains Quarum Trench Gnomes named says the mana it makes is replaced, with no end" $ do
    gnomes <- S.printingOf s registry "Quarum Trench Gnomes"
    plains <- S.printingOf s registry "Plains"
    card <- S.cardOf s registry "Quarum Trench Gnomes"
    ability <- maybe (Spec.assertFailure s "the Gnomes have no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (source, g1) = S.addPermanent gnomes S.alice (Setup.emptyGame S.bothPlayers)
        (target, g2) = S.addPermanent plains S.bob g1
        (twin, g3) = S.addPermanent plains S.bob g2
        gs = S.runPure (aimedAt ((== Just target) . Recipient.objectOf)) (primedMain g3) (Activate.activateAbility S.alice source ability >> Engine.Stack.resolveTop)
        line = [Text.pack "Affected by Quarum Trench Gnomes: the mana it makes is replaced (for the rest of the game)"]
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) line
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
    Spec.assertEqWith s "after cleanup" (affectedLines S.bob (cleanedUp gs) target) line
  Spec.it s "CR 614.1a a creature Kill-Suit Cultist named says damage to it is replaced" $ do
    (_, target, twin, gs) <- activatedAt s registry "Kill-Suit Cultist" "Swamp" 0
    Spec.assertEqWith s "the target" (affectedLines S.bob gs target) [Text.pack "Affected by Kill-Suit Cultist: damage to it is replaced or prevented (until end of turn)"]
    Spec.assertEqWith s "its twin" (affectedLines S.bob gs twin) []
  -- "Regenerate this creature" names no subject: the source is it.
  Spec.it s "CR 701.19a Clay Statue's own regeneration is on the Statue" $ do
    (statue, target, _, gs) <- activatedAt s registry "Clay Statue" "Island" 0
    Spec.assertEqWith s "the Statue" (affectedLines S.bob gs statue) [Text.pack "Affected by its own ability: its destruction is replaced (until end of turn)"]
    Spec.assertEqWith s "a bystander" (affectedLines S.bob gs target) []
  -- CR 614.9: the target is where the damage goes, so nothing of it is replaced.
  Spec.it s "CR 614.9 Nomads en-Kor's damage is replaced, and not that of the creature it is redirected to" $ do
    nomads <- S.printingOf s registry "Nomads en-Kor"
    piker <- S.printingOf s registry "Goblin Piker"
    card <- S.cardOf s registry "Nomads en-Kor"
    ability <- maybe (Spec.assertFailure s "Nomads en-Kor has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (source, g1) = S.addPermanent nomads S.alice (Setup.emptyGame S.bothPlayers)
        (target, g2) = S.addPermanent piker S.alice g1
        gs = S.runPure (aimedAt ((== Just target) . Recipient.objectOf)) (primedMain g2) (Activate.activateAbility S.alice source ability >> Engine.Stack.resolveTop)
    Spec.assertEqWith s "the Nomads" (affectedLines S.bob gs source) [Text.pack "Affected by its own ability: damage to it is replaced or prevented (until end of turn)"]
    Spec.assertEqWith s "the Piker" (affectedLines S.bob gs target) []
  -- CR 609.7: the target is the damage's source, so nothing dealt to it is prevented.
  Spec.it s "CR 615.1 a creature Fend Off named, whose own damage is prevented, says nothing" $ do
    (target, _, gs) <- sprayed s registry "Fend Off" "Plains" "Hill Giant"
    Spec.assertEqWith s "a row waits" (Foldable.length (StoredEffects.replacements (GameState.stored gs))) 1
    Spec.assertEqWith s "no line" (affectedLines S.bob gs target) []

  -- CR 702.57a / 602.2a: Steeling Stance's forecast ability shows its card only
  -- until it leaves the stack, and the card stays in alice's hand.
  Spec.it s "CR 400.2 a source in a hand is named, and its object told, only to the seat that sees it" $ do
    plains <- S.printingOf s registry "Plains"
    stance <- S.printingOf s registry "Steeling Stance"
    card <- S.cardOf s registry "Steeling Stance"
    piker <- S.printingOf s registry "Goblin Piker"
    ability <- maybe (Spec.assertFailure s "Steeling Stance has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (target, placed) = S.addPermanent piker S.alice (S.landsFor plains S.alice 1 (Setup.emptyGame S.bothPlayers))
        (source, staged) = S.addHandCard stance S.alice placed
        gs = settledReveals (S.runPure (aimedAt ((== Just target) . Recipient.objectOf)) staged (Activate.activateAbility S.alice source ability >> Engine.Stack.resolveTop))
        told pid = fmap (\entry -> (AffectedBy.source entry, AffectedBy.name entry)) (affectedOf pid gs target)
    Spec.assertEqWith s "alice's" (told S.alice) [(Just source, Just (S.printingName stance))]
    Spec.assertEqWith s "bob's" (told S.bob) [(Nothing, Nothing)]
    Spec.assertEqWith s "bob's sheet" (affectedLines S.bob gs target) [Text.pack "Affected by a hidden card: power and toughness (until end of turn)"]
  Spec.it s "CR 205.3 a type line shows its subtypes as printed, in the web client and to a play seat" $ do
    mine <- S.printingOf s registry "Urza's Mine"
    prototype <- S.printingOf s registry "Arcbound Prototype"
    let (_, g1) = S.addPermanent mine S.alice (Setup.emptyGame S.bothPlayers)
        (_, gs) = S.addPermanent prototype S.alice g1
        view = PlayerView.viewFor (Viewpoint.Seat S.bob) gs
        permanents = PlayerView.Type.battlefield view
        lines' = foldMap (Either.fromRight [] . Wording.details Wording.unnamed (const (Right Nothing)) view) permanents
    Spec.assertEqWith s "the web client's type lines" (List.sort (fmap (Web.Card.fullType . Web.Card.MkLive) permanents)) (fmap Text.pack ["Artifact Creature \8212 Assembly-Worker", "Land \8212 Urza's Mine"])
    Spec.assertEqWith s "a play seat's type lines" (List.sort (filter (Text.isInfixOf (Text.pack "\8212")) lines')) (fmap Text.pack ["Artifact Creature \8212 Assembly-Worker", "Land \8212 Urza's Mine"])
  -- bob passes last, so a stale holder would read bob while alice answers.
  Spec.it s "CR 117.3b no seat holds priority while Dragon's Claw's trigger asks alice its may" $ do
    claw <- S.printingOf s registry "Dragon's Claw"
    mountain <- S.printingOf s registry "Mountain"
    goblin <- S.printingOf s registry "Raging Goblin"
    let (_, g1) = S.addPermanent claw S.alice (Setup.emptyGame S.bothPlayers)
        (_, g2) = S.addPermanent mountain S.alice g1
        (spell, g3) = S.addHandCard goblin S.alice g2
        board =
          g3
            { GameState.turn =
                (GameState.turn g3)
                  { TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.priority = Just S.alice
                  }
            }
        answer :: Asked.Asked GameState.GameState r -> State.State [(PlayerId.PlayerId, Maybe PlayerId.PlayerId, Maybe PlayerId.PlayerId)] r
        answer question = case Asked.prompt question of
          prompt@(Prompt.ChooseOptional _ pid _ _ _ _) -> do
            let gs = Asked.game question
            State.modify' (<> [(pid, TurnRegisters.priority (GameState.turn gs), PlayerView.Type.priority (PlayerView.viewFor (Viewpoint.Seat pid) gs))])
            pure (S.identityAnswer prompt)
          prompt -> pure (S.identityAnswer prompt)
        asked = State.execState (Engine.runGameAsked answer board (S.cast S.alice spell >> Engine.priorityLoop)) []
    Spec.assertEqWith s "alice is asked, with nobody holding priority" asked [(S.alice, Nothing, Nothing)]
  -- Goblin Battle Jester's trigger asks alice its target in the settle, which
  -- follows the step's first grant (cast before the loop) or her cast (inside).
  Spec.it s "CR 117.5 / 117.3c no seat holds priority while Goblin Battle Jester's trigger asks its target" $ do
    jester <- S.printingOf s registry "Goblin Battle Jester"
    mountain <- S.printingOf s registry "Mountain"
    goblin <- S.printingOf s registry "Raging Goblin"
    let (_, g1) = S.addPermanent jester S.alice (Setup.emptyGame S.bothPlayers)
        (_, g2) = S.addPermanent mountain S.alice g1
        (_, g3) = S.addPermanent goblin S.bob g2
        (spell, g4) = S.addHandCard goblin S.alice g3
        board =
          g4
            { GameState.turn =
                (GameState.turn g4)
                  { TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.PrecombatMain
                  }
            }
        answer :: Asked.Asked GameState.GameState r -> State.State [(PlayerId.PlayerId, Maybe PlayerId.PlayerId)] r
        answer question = case Asked.prompt question of
          prompt@(Prompt.ChooseTargets _ pid _ _) -> do
            State.modify' (<> [(pid, TurnRegisters.priority (GameState.turn (Asked.game question)))])
            pure (S.identityAnswer prompt)
          prompt -> pure (S.castAnswer prompt)
        asked script = State.execState (Engine.runGameAsked answer board script) []
    Spec.assertEqWith s "at the first grant" (asked (S.cast S.alice spell >> Engine.priorityLoop)) [(S.alice, Nothing)]
    Spec.assertEqWith s "after her cast" (asked Engine.priorityLoop) [(S.alice, Nothing)]
  Spec.it s "CR 724.4 a seat making another player's decisions sees that player's hand" $ do
    started0 <- started s registry
    let row =
          PlayerControl.MkPlayerControl
            { PlayerControl.decider = Decider.MkDecider S.alice,
              PlayerControl.duration = ControlDuration.UntilTurnEnds,
              PlayerControl.manaFromLandsOnly = False,
              PlayerControl.timestamp = Timestamp.MkTimestamp 0
            }
        gs = started0 {GameState.control = Map.singleton S.bob (row :| [])}
    Spec.assertEqWith s "alice sees bob's hand" (fmap (Foldable.length . SeatView.hand) (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))) (Just 7)
    Spec.assertEqWith s "without control she does not" (fmap (Foldable.length . SeatView.hand) (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat S.alice) started0))) (Just 0)
  -- A Killer Among Us's ruling: alice's secret creature type is on her view of
  -- the Killer once her ChoseSecretly entry has left the log, and on bob's only
  -- while he makes her decisions (CR 724.4).
  Spec.it s "CR 724.4 a secret choice shows on its object to its chooser and whoever controls them" $ do
    killer <- S.printingOf s registry "A Killer Among Us"
    forest <- S.printingOf s registry "Forest"
    let (spell, staged) = S.addHandCard killer S.alice (S.landsFor forest S.alice 5 (Setup.emptyGame S.bothPlayers))
        resolved = S.runPure S.identityAnswer (primedMain staged) (S.cast S.alice spell >> Engine.priorityLoop)
        gs = Game.overTurn (\registers -> registers {TurnRegisters.events = Seq.empty}) resolved
        chosen = fmap (ObjectChoices.subtype . Object.chosen) (filter (\o -> (Object.zone o == Zone.Battlefield) && not (Map.null (ObjectChoices.players (Object.chosen o)))) (Map.elems (GameState.objects gs)))
        shown = shownTo . Viewpoint.Seat
        shownTo viewpoint g = fmap (ObjectChoices.subtype . ObjectView.chosen) (filter (not . Map.null . ObjectChoices.players . ObjectView.chosen) (PlayerView.Type.battlefield (PlayerView.viewFor viewpoint g)))
        row =
          PlayerControl.MkPlayerControl
            { PlayerControl.decider = Decider.MkDecider S.bob,
              PlayerControl.duration = ControlDuration.UntilTurnEnds,
              PlayerControl.manaFromLandsOnly = False,
              PlayerControl.timestamp = Timestamp.MkTimestamp 0
            }
        controlled = gs {GameState.control = Map.singleton S.alice (row :| [])}
    Spec.assertBool s (Foldable.length chosen == 1 && not (Foldable.any Map.null chosen)) ("alice secretly chose one type: " <> show chosen)
    Spec.assertEqWith s "bob's log does not announce it" (filter (Text.isInfixOf (Text.pack "chooses")) (loggedFor S.bob resolved)) []
    Spec.assertEqWith s "no log entry is left to tell it" (PlayerView.Type.witnessed (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)) []
    Spec.assertEqWith s "alice sees her type" (shown S.alice gs) chosen
    Spec.assertEqWith s "bob does not" (shown S.bob gs) [Map.empty]
    Spec.assertEqWith s "bob making alice's decisions does" (shown S.bob controlled) chosen
    Spec.assertEqWith s "it is not public" (shownTo Viewpoint.Public gs) [Map.empty]
    Spec.assertEqWith s "it is some seat's" (shownTo Viewpoint.EverySeat gs) chosen
    Spec.assertEqWith s "the whole view shows it" (shownTo Viewpoint.Everything gs) chosen
  -- Stalking Leonin's secret opponent likewise: carol, whom neither bob nor
  -- carol may see alice chose, though both see that she chose in secret.
  Spec.it s "CR 724.4 a player chosen in secret shows on its object to its chooser alone" $ do
    leonin <- S.printingOf s registry "Stalking Leonin"
    plains <- S.printingOf s registry "Plains"
    let (spell, staged) = S.addHandCard leonin S.alice (S.landsFor plains S.alice 3 (Setup.emptyGame S.threePlayers))
        carolChosen :: Prompt.Prompt r -> r
        carolChosen prompt = case prompt of
          Prompt.ChooseOpponent {} -> S.carol
          _ -> S.identityAnswer prompt
        gs = S.runPure carolChosen (primedMain staged) (S.cast S.alice spell >> Engine.priorityLoop)
        shownTo viewpoint = foldMap (Map.elems . ObjectChoices.players . ObjectView.chosen) (PlayerView.Type.battlefield (PlayerView.viewFor viewpoint gs))
        whole = [Map.fromList [(PlayerChoice.ChosenPlayer ChoiceOrdinal.First, S.carol), (PlayerChoice.SecretChooser, S.alice)]]
        redacted = [Map.singleton PlayerChoice.SecretChooser S.alice]
    Spec.assertEqWith s "bob does not see her" (shownTo (Viewpoint.Seat S.bob)) redacted
    Spec.assertEqWith s "nor does carol" (shownTo (Viewpoint.Seat S.carol)) redacted
    Spec.assertEqWith s "nor is she public" (shownTo Viewpoint.Public) redacted
    Spec.assertEqWith s "alice does" (shownTo (Viewpoint.Seat S.alice)) whole
  -- CR 614.1c: Painter's Servant's colour, chosen in the open, is on its view
  -- for every seat.
  Spec.it s "CR 614.1c an open choice shows on its object to every seat" $ do
    servant <- S.printingOf s registry "Painter's Servant"
    mountain <- S.printingOf s registry "Mountain"
    let (spell, staged) = S.addHandCard servant S.alice (S.landsFor mountain S.alice 2 (Setup.emptyGame S.bothPlayers))
        gs = S.runPure S.identityAnswer (primedMain staged) (S.cast S.alice spell >> Engine.priorityLoop)
        chosen = fmap (ObjectChoices.colors . Object.chosen) (filter (\o -> (Object.zone o == Zone.Battlefield) && not (Map.null (ObjectChoices.colors (Object.chosen o)))) (Map.elems (GameState.objects gs)))
        shown pid = fmap (ObjectChoices.colors . ObjectView.chosen) (filter (not . Map.null . ObjectChoices.colors . ObjectView.chosen) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat pid) gs)))
    Spec.assertEqWith s "the Servant chose a colour" (Foldable.length chosen) 1
    Spec.assertEqWith s "alice sees it" (shown S.alice) chosen
    Spec.assertEqWith s "bob sees it" (shown S.bob) chosen
  -- CR 608.2d: Brave the Elements' colour, chosen as it resolves and on no
  -- permanent after, is told in the other seat's log.
  Spec.it s "CR 608.2d a choice announced as a spell resolves is in every seat's log" $ do
    brave <- S.printingOf s registry "Brave the Elements"
    plains <- S.printingOf s registry "Plains"
    let (spell, staged) = S.addHandCard brave S.alice (S.landsFor plains S.alice 1 (Setup.emptyGame S.bothPlayers))
        gs = S.runPure S.identityAnswer (primedMain staged) (S.cast S.alice spell >> Engine.priorityLoop)
        told = filter (Text.isInfixOf (Text.pack "chooses")) (loggedFor S.bob gs)
    Spec.assertEqWith s "bob's log names alice's colour" told [Text.pack "Player 1 chooses white for Brave the Elements."]
  Spec.it s "CR 608.2d a player chosen as a spell resolves is in every seat's log" $ do
    handoff <- S.printingOf s registry "Fateful Handoff"
    bears <- S.printingOf s registry "Grizzly Bears"
    swamp <- S.printingOf s registry "Swamp"
    let (spell, staged) = S.addHandCard handoff S.alice (snd (S.addObjectIn Zone.Battlefield bears S.alice (S.landsFor swamp S.alice 4 (Setup.emptyGame S.bothPlayers))))
        gs = S.runPure S.identityAnswer (primedMain staged) (S.cast S.alice spell >> Engine.priorityLoop)
        told = filter (Text.isInfixOf (Text.pack "chooses")) (loggedFor S.bob gs)
    Spec.assertEqWith s "bob's log names him" told [Text.pack "Player 1 chooses you for Fateful Handoff."]
  -- CR 608.2d: bob's guess for alice's Liar's Pendulum is told in alice's log.
  Spec.it s "CR 608.2d a guess is in every seat's log" $ do
    pendulum <- S.printingOf s registry "Liar's Pendulum"
    card <- S.cardOf s registry "Liar's Pendulum"
    island <- S.printingOf s registry "Island"
    ability <- maybe (Spec.assertFailure s "Liar's Pendulum has no activated ability") pure (Maybe.listToMaybe (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card))))
    let (source, placed) = S.addPermanent pendulum S.alice (S.landsFor island S.alice 2 (Setup.emptyGame S.bothPlayers))
        answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.ChooseCardName {} -> CardName.MkCardName (Text.pack "Hill Giant")
          _ -> aimedAt (== Recipient.ToPlayer S.bob) p
        gs = S.runPure answer (primedMain placed) (Activate.activateAbility S.alice source ability >> Engine.priorityLoop)
        told = filter (Text.isInfixOf (Text.pack "guesses")) (loggedFor S.alice gs)
    Spec.assertEqWith s "alice's log names bob's guess" told [Text.pack "Player 2 guesses yes for Liar's Pendulum."]
  Spec.it s "CR 608.2d a card name chosen as a spell resolves is in every seat's log" $ do
    ban <- S.printingOf s registry "Conjurer's Ban"
    plains <- S.printingOf s registry "Plains"
    swamp <- S.printingOf s registry "Swamp"
    let (spell, staged) = S.addHandCard ban S.alice (S.landsFor swamp S.alice 1 (S.landsFor plains S.alice 1 (Setup.emptyGame S.bothPlayers)))
        naming :: Prompt.Prompt r -> r
        naming p = case p of
          Prompt.ChooseCardName {} -> CardName.MkCardName (Text.pack "Shock")
          _ -> S.identityAnswer p
        gs = S.runPure naming (primedMain staged) (S.cast S.alice spell >> Engine.priorityLoop)
        told = filter (Text.isInfixOf (Text.pack "chooses")) (loggedFor S.bob gs)
    Spec.assertEqWith s "bob's log names the name" told [Text.pack "Player 1 chooses Shock for Conjurer's Ban."]
  -- CR 400.2: that a card of the hand is targeted or enchanted is public, which
  -- one it is not. Alice is the positive of every line bob is the negative of.
  Spec.it s "an opponent is not told which card in a hand Don't Worry About It targets, enchants or came off" $ do
    aura <- S.printingOf s registry "Don't Worry About It"
    bears <- S.printingOf s registry "Grizzly Bears"
    giant <- S.printingOf s registry "Hill Giant"
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    let (chosen, withBears) = S.addObjectIn Zone.Hand bears S.alice (S.landsFor forest S.alice 1 (S.landsFor island S.alice 2 (Setup.emptyGame S.bothPlayers)))
        (spell, staged) = S.addHandCard aura S.alice (snd (S.addObjectIn Zone.Hand giant S.alice withBears))
        answer :: Prompt.Prompt r -> r
        answer = aimedAt (== Recipient.ToObject chosen)
        cast = S.runPure answer (primedMain staged) (S.cast S.alice spell)
        enchanting = S.runPure answer cast Engine.priorityLoop
        tucked = S.runPure answer enchanting (Event.changeZone Settle.none chosen Zone.Library >> Engine.settleForPriority)
        seenBy seat = PlayerView.viewFor (Viewpoint.Seat seat)
        targets seat = Foldable.concatMap ObjectView.targets (PlayerView.Type.stack (seenBy seat cast))
        hosts seat = Maybe.mapMaybe ObjectView.attachedTo (PlayerView.Type.battlefield (seenBy seat enchanting))
        naming seat gs =
          Foldable.length . filter id . flip fmap (PlayerView.Type.witnessed (seenBy seat gs)) $ \logged -> case LoggedEvent.event logged of
            GameEvent.BecameTarget became -> BecameTarget.targeted became == Recipient.ToObject chosen
            GameEvent.BecameAttached became -> BecameAttached.host became == Recipient.ToObject chosen
            GameEvent.BecameUnattached became -> BecameUnattached.host became == Recipient.ToObject chosen
            _ -> False
    Spec.assertEqWith s "alice sees what it targets" (targets S.alice) [Recipient.ToObject chosen]
    Spec.assertEqWith s "bob does not" (targets S.bob) []
    Spec.assertEqWith s "alice sees what it enchants" (hosts S.alice) [Recipient.ToObject chosen]
    Spec.assertEqWith s "bob does not" (hosts S.bob) []
    Spec.assertEqWith s "alice is told of both" (naming S.alice enchanting) 2
    Spec.assertEqWith s "bob of neither" (naming S.bob enchanting) 0
    Spec.assertEqWith s "alice is told what it came off" (naming S.alice tucked) 3
    Spec.assertEqWith s "bob still is not" (naming S.bob tucked) 0
  Spec.it s "a look reaches only its audience" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, placed) = S.addObjectIn Zone.Hand piker S.alice (Setup.emptyGame S.bothPlayers)
        look =
          LoggedEvent.MkLoggedEvent
            { LoggedEvent.group = EventGroup.first,
              LoggedEvent.event =
                GameEvent.Looked
                  Looked.MkLooked
                    { Looked.player = S.alice,
                      Looked.card = oid,
                      Looked.characteristics = Projection.project oid placed,
                      Looked.audience = Set.singleton S.alice
                    },
              LoggedEvent.audience = Nothing
            }
        gs =
          placed
            { GameState.turn =
                (GameState.turn placed)
                  { TurnRegisters.events = TurnRegisters.events (GameState.turn placed) |> look
                  }
            }
    Spec.assertEqWith s "alice witnessed it" (Foldable.length (PlayerView.Type.witnessed (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))) 1
    Spec.assertEqWith s "bob did not" (Foldable.length (PlayerView.Type.witnessed (PlayerView.viewFor (Viewpoint.Seat S.bob) gs))) 0
    let lastTurn = S.withLastTurn (Seq.singleton look) placed
    Spec.assertEqWith s "bob did not, read a turn later" (Foldable.length (PlayerView.Type.witnessedLastTurn (PlayerView.viewFor (Viewpoint.Seat S.bob) lastTurn))) 0
    Spec.assertEqWith s "alice witnessed it, read a turn later" (Foldable.length (PlayerView.Type.witnessedLastTurn (PlayerView.viewFor (Viewpoint.Seat S.alice) lastTurn))) 1
    Spec.assertEqWith s "alice's drawing" (drawnFor S.alice gs) [Text.pack "Player 1 looks at Goblin Piker."]
  Spec.it s "CR 601.2a / 701.9a / 119.3 a spell cast, its discards, its damage and a life change are witnessed by both seats, by name" $ do
    let lands = [("s1", "Swamp"), ("s2", "Swamp"), ("s3", "Swamp"), ("m1", "Mountain"), ("m2", "Mountain"), ("p1", "Plains"), ("p2", "Plains")]
        mine =
          (S.battlefield S.alice (fmap (uncurry S.settled) lands))
            { Seat.hand = Seq.fromList [S.aliased "forest" (S.cardSetup "Forest"), S.aliased "rot" (S.cardSetup "Mind Rot"), S.aliased "hammer" (S.cardSetup "Volcanic Hammer"), S.aliased "nectar" (S.cardSetup "Sacred Nectar")]
            }
        setup = S.board (mine :| [S.hand S.bob [S.cardSetup "Hill Giant", S.cardSetup "Grizzly Bears"]]) S.alice S.precombatMain
        paying refs = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) refs)}
        -- CR 605.3a: a payment with sources left over ends by declining one.
        atBob refs = (paying refs) {Choices.targets = Just [S.seatRef S.bob], Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) refs <> [Nothing])}
        script =
          S.turn
            1
            [ S.on S.precombatMain S.alice (S.castAction (S.aliasRef "rot") (atBob ["s1", "s2", "s3"])),
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice (S.castAction (S.aliasRef "hammer") (atBob ["m1", "m2"])),
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice (S.castAction (S.aliasRef "nectar") (paying ["p1", "p2"])),
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice (S.playLand (S.aliasRef "forest"))
            ]
        sentences =
          fmap
            Text.pack
            [ "Player 1 plays Forest.",
              "Player 1 casts Mind Rot.",
              "Player 2 discards Hill Giant.",
              "Player 2 discards Grizzly Bears.",
              "Player 1 casts Volcanic Hammer.",
              "Volcanic Hammer deals 3 damage to Player 2.",
              "Player 2 loses 3 life.",
              "Player 1 casts Sacred Nectar.",
              "Player 1 gains 4 life."
            ]
    gs <- S.play s registry setup script S.priorityGame
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let seen = witnessedBy pid gs
          seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
      Spec.assertEqWith
        s
        (seat <> "CR 601.2a every cast, by its caster and name")
        ( do
            GameEvent.SpellCast c <- seen
            pure (SpellWasCast.player c, ProjectedCharacteristics.names (SpellWasCast.characteristics c))
        )
        (fmap (\n -> (S.alice, Set.singleton (CardName.MkCardName (Text.pack n)))) ["Mind Rot", "Volcanic Hammer", "Sacred Nectar"])
      Spec.assertEqWith
        s
        (seat <> "CR 701.9a both discards")
        ( do
            GameEvent.Discarded d <- seen
            pure (Discarded.player d)
        )
        [S.bob, S.bob]
      Spec.assertEqWith
        s
        (seat <> "CR 404.2 both discarded cards landing face up")
        ( Set.fromList
            ( do
                GameEvent.Moved m <- seen
                Monad.guard (ZoneChange.from (Moved.change m) == Zone.Hand)
                Monad.guard (ZoneChange.to (Moved.change m) == Zone.Graveyard)
                pure (ProjectedCharacteristics.names (Moved.characteristics m))
            )
        )
        (Set.fromList (fmap (Set.singleton . CardName.MkCardName . Text.pack) ["Hill Giant", "Grizzly Bears"]))
      Spec.assertEqWith
        s
        (seat <> "CR 120.3a the damage")
        ( do
            GameEvent.DamageDealt d <- seen
            pure (DamageEvent.amount d, DamageEvent.target d)
        )
        [(3, Recipient.ToPlayer S.bob)]
      Spec.assertEqWith
        s
        (seat <> "CR 119.3 the life lost and gained")
        ( do
            GameEvent.LifeLost l <- seen
            pure (LifeChange.amount l),
          do
            GameEvent.LifeGained l <- seen
            pure (LifeChange.amount l)
        )
        ([3], [4])
      Spec.assertEqWith s (seat <> "drawn") (List.sort (filter (\x -> Foldable.elem x sentences) (drawnFor pid gs))) (List.sort sentences)
    Spec.assertEqWith s "CR 601.2g the lands paying for a spell, told to its caster's opponent as one line beside the cast" (take 2 (loggedFor S.bob gs)) (fmap Text.pack ["Player 1 gets mana from Swamp, Swamp and Swamp.", "Player 1 casts Mind Rot."])
    Spec.assertEqWith s "CR 120.3a / 700.13 / 700.14 logged, life lost to damage told by the damage, the crime and the mana spent not told" (loggedFor S.alice gs) (fmap Text.pack ["You get mana from Swamp, Swamp and Swamp.", "You cast Mind Rot.", "Mind Rot targets Player 2.", "Player 2 discards Hill Giant.", "Player 2 discards Grizzly Bears.", "Mind Rot is put into your graveyard from the stack.", "You get mana from Mountain and Mountain.", "You cast Volcanic Hammer.", "Volcanic Hammer targets Player 2.", "Volcanic Hammer deals 3 damage to Player 2.", "Volcanic Hammer is put into your graveyard from the stack.", "You get mana from Plains and Plains.", "You cast Sacred Nectar.", "You gain 4 life.", "Sacred Nectar is put into your graveyard from the stack.", "You play Forest."])
  Spec.it s "CR 508.1 / 509.1 / 510.2 attackers, blockers, combat damage and the creatures that died are witnessed by both seats, by name" $ do
    let setup = S.duel S.declareAttackers [S.settled "bear" "Grizzly Bears", S.settled "giant" "Hill Giant"] [S.settled "lizard" "Lizard Warrior"]
        script =
          S.turn
            1
            [ S.on S.declareAttackers S.alice (S.attack [S.aliasRef "bear", S.aliasRef "giant"]),
              S.on S.declareBlockers S.bob (S.block [(S.aliasRef "lizard", S.aliasRef "bear")])
            ]
        sentences =
          fmap
            Text.pack
            [ "Grizzly Bears attacks Player 2.",
              "Hill Giant attacks Player 2.",
              "Lizard Warrior blocks Grizzly Bears.",
              "Grizzly Bears deals 2 damage to Lizard Warrior.",
              "Lizard Warrior deals 4 damage to Grizzly Bears.",
              "Hill Giant deals 3 damage to Player 2.",
              "Player 2 loses 3 life.",
              "Grizzly Bears is put into Player 1's graveyard from the battlefield.",
              "Lizard Warrior is put into Player 2's graveyard from the battlefield."
            ]
    gs <- S.play s registry setup script S.combatGame
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let seen = witnessedBy pid gs
          seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
          died = do
            GameEvent.Moved m <- seen
            Monad.guard (ZoneChange.from (Moved.change m) == Zone.Battlefield)
            Monad.guard (ZoneChange.to (Moved.change m) == Zone.Graveyard)
            pure (ProjectedCharacteristics.names (Moved.characteristics m))
      Spec.assertEqWith
        s
        (seat <> "CR 508.1 both attackers, at bob")
        ( do
            GameEvent.AttackerDeclared a <- seen
            pure (AttackerDeclared.target a)
        )
        [AttackTarget.OfPlayer S.bob, AttackTarget.OfPlayer S.bob]
      Spec.assertEqWith
        s
        (seat <> "CR 509.1 the block")
        ( Foldable.length
            ( do
                GameEvent.BecameBlocking _ <- seen
                pure ()
            )
        )
        1
      Spec.assertEqWith
        s
        (seat <> "CR 510.2 the damage")
        ( List.sort
            ( do
                GameEvent.DamageDealt d <- seen
                pure (DamageEvent.amount d)
            )
        )
        [2, 3, 4]
      Spec.assertEqWith s (seat <> "CR 704.5g both creatures that died") (Set.fromList died) (Set.fromList (fmap (Set.singleton . CardName.MkCardName . Text.pack) ["Grizzly Bears", "Lizard Warrior"]))
      Spec.assertEqWith s (seat <> "drawn") (List.sort (filter (\x -> Foldable.elem x sentences) (drawnFor pid gs))) (List.sort sentences)
  Spec.it s "CR 603.10a a permanent put from the battlefield into a library is witnessed by both seats, by name" $ do
    let mine =
          (S.battlefield S.alice (fmap (uncurry S.settled) [("i1", "Island"), ("i2", "Island"), ("i3", "Island")]))
            { Seat.hand = Seq.singleton (S.aliased "ebb" (S.cardSetup "Time Ebb"))
            }
        setup = S.board (mine :| [S.battlefield S.bob [S.settled "giant" "Hill Giant"]]) S.alice S.precombatMain
        choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) ["i1", "i2", "i3"])}
        script = S.turn 1 [S.on S.precombatMain S.alice (S.castAction (S.aliasRef "ebb") choices)]
    gs <- S.play s registry setup script S.priorityGame
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
      Spec.assertEqWith
        s
        (seat <> "CR 603.10a the giant, seen leaving")
        ( do
            GameEvent.Moved m <- witnessedBy pid gs
            Monad.guard (ZoneChange.to (Moved.change m) == Zone.Library)
            pure (ProjectedCharacteristics.names (Moved.characteristics m))
        )
        [Set.singleton (CardName.MkCardName (Text.pack "Hill Giant"))]
      Spec.assertBool s (Foldable.elem (Text.pack "Hill Giant moves from the battlefield to Player 2's library.") (drawnFor pid gs)) (seat <> "drawn")
  Spec.it s "CR 701.23a a search is logged as one line, not a line per card looked at" $ do
    let mine =
          (S.battlefield S.alice (fmap (uncurry S.settled) [("f1", "Forest"), ("f2", "Forest"), ("f3", "Forest")]))
            { Seat.hand = Seq.singleton (S.aliased "wayfinder" (S.cardSetup "Civic Wayfinder")),
              Seat.library = Seq.fromList (S.aliased "found" (S.cardSetup "Forest") : fmap (\n -> S.aliased ("bears" <> show n) (S.cardSetup "Grizzly Bears")) [1 :: Int .. 29])
            }
        setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) ["f1", "f2", "f3"])}
        answering prompt labels = Move.Answer (Answer.MkAnswer (Text.pack prompt) (Reply.Array (fmap (Reply.Text . Text.pack) labels)) False)
        script =
          S.turn
            1
            [ S.on S.precombatMain S.alice (S.castAction (S.aliasRef "wayfinder") choices),
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice (Move.ChooseOptional OptionalDecision.Exercises),
              S.on S.precombatMain S.alice (answering "Search" ["$found"]),
              S.on S.precombatMain S.alice (answering "Shuffle" (fmap (\n -> "$bears" <> show n) [1 :: Int .. 29]))
            ]
    gs <- S.play s registry setup script S.priorityGame
    Spec.assertEqWith s "alice's log" (loggedFor S.alice gs) (fmap Text.pack ["You get mana from Forest, Forest and Forest.", "You cast Civic Wayfinder.", "Civic Wayfinder moves from the stack to the battlefield.", "Civic Wayfinder's ability triggers: \"When Civic Wayfinder enters, you may search your library for a basic land card, reveal it, put it into your hand, then shuffle.\"", "You search your library.", "You reveal Forest.", "Forest moves from your library to your hand.", "Your library is shuffled."])
  Spec.it s "CR 400.2 / 701.23a a land searched out onto the battlefield is witnessed by both seats as it arrives, the rest of the library by neither" $ do
    let mine =
          (S.battlefield S.alice (fmap (uncurry S.settled) [("f1", "Forest"), ("f2", "Forest"), ("f3", "Forest")]))
            { Seat.hand = Seq.singleton (S.aliased "wilds" (S.cardSetup "Untamed Wilds")),
              Seat.library = Seq.fromList [S.aliased "hill" (S.cardSetup "Hill Giant"), S.aliased "found" (S.cardSetup "Plains")]
            }
        setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) ["f1", "f2", "f3"])}
        answering prompt label = Move.Answer (Answer.MkAnswer (Text.pack prompt) (Reply.Array [Reply.Text (Text.pack label)]) False)
        script =
          S.turn
            1
            [ S.on S.precombatMain S.alice (S.castAction (S.aliasRef "wilds") choices),
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice (answering "Search" "$found"),
              S.on S.precombatMain S.alice (answering "Shuffle" "$hill")
            ]
    gs <- S.play s registry setup script S.priorityGame
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
      Spec.assertEqWith
        s
        (seat <> "CR 400.2 the land, seen arriving")
        ( do
            GameEvent.Moved m <- witnessedBy pid gs
            Monad.guard (ZoneChange.from (Moved.change m) == Zone.Library)
            pure (ProjectedCharacteristics.names (Moved.characteristics m))
        )
        [Set.singleton (CardName.MkCardName (Text.pack "Plains"))]
      Spec.assertBool s (Foldable.elem (Text.pack "Plains moves from Player 1's library to the battlefield.") (drawnFor pid gs)) (seat <> "drawn")
    Spec.assertBool s (not (List.isInfixOf "Hill Giant" (encodedFor S.bob gs))) "CR 701.23a the card alice saw searching reaches no part of bob's view"
  -- Beacon of Destruction's shuffle keeps the Giant on top, where alice sees it
  -- before and after through Vizier of the Menagerie, a look no event logs; the
  -- Bears reached no seat.
  Spec.it s "CR 701.24a a library card whose id reached a seat comes out of the shuffle a new object" $ do
    let mountains = fmap (\n -> "m" <> show n) [1 :: Int .. 5]
        mine =
          (S.battlefield S.alice (S.settled "vizier" "Vizier of the Menagerie" : fmap (\x -> S.settled x "Mountain") mountains))
            { Seat.hand = Seq.singleton (S.aliased "beacon" (S.cardSetup "Beacon of Destruction")),
              Seat.library = Seq.fromList [S.aliased "giant" (S.cardSetup "Hill Giant"), S.aliased "bears" (S.cardSetup "Grizzly Bears")]
            }
        setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.targets = Just [S.seatRef S.bob], Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) mountains)}
        answering prompt labels = Move.Answer (Answer.MkAnswer (Text.pack prompt) (Reply.Array (fmap (Reply.Text . Text.pack) labels)) False)
        script =
          S.turn
            1
            [ S.on S.precombatMain S.alice (S.castAction (S.aliasRef "beacon") choices),
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice (answering "Shuffle" ["$giant", "$bears", "Beacon of Destruction"])
            ]
        seenLibrary gs = do
          seat <- Maybe.maybeToList (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
          o <- SeatView.library seat
          pure (ObjectView.object o, fmap ProjectedCharacteristics.names (ObjectView.characteristics o))
        giantName = Just (Set.singleton (CardName.MkCardName (Text.pack "Hill Giant")))
    built <- S.buildBoardOrFail s registry setup
    let labelled name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
    giant <- labelled "giant"
    bears <- labelled "bears"
    after <- S.play s registry setup script S.priorityGame
    Spec.assertEqWith s "CR 701.24a alice sees a Hill Giant atop her library after the shuffle, under a new id" (fmap (\(oid, names) -> (oid == giant, names)) (seenLibrary after)) [(False, giantName)]
    Spec.assertEqWith s "the Bears no seat saw keeps its id" (Game.zoneOf bears after) (Just Zone.Library)
    Spec.assertEqWith s "before the shuffle alice saw the Giant under its id" (seenLibrary (Staged.state built)) [(giant, giantName)]
    Spec.assertEqWith s "Beacon of Destruction shuffled itself in" (Foldable.length (Game.zoneMembers Zone.Library S.alice after)) 3
  -- A reveal on alice's turn, then bob's turn begins and alice's library is
  -- shuffled: bob's view still names the Giant by last turn's reveal.
  Spec.it s "CR 701.24a a library card revealed on an earlier turn comes out of the shuffle a new object" $ do
    giantCard <- S.printingOf s registry "Hill Giant"
    bearsCard <- S.printingOf s registry "Grizzly Bears"
    let (bears, g0) = S.addLibraryCard bearsCard S.alice (Setup.emptyGame S.bothPlayers)
        (giant, g1) = S.addLibraryCard giantCard S.alice g0
        (_, revealed) = Engine.runGamePure S.castAnswer g1 (Event.reveal RevealCause.Ordinary S.alice giant)
        (_, after) = Engine.runGamePure S.castAnswer (Engine.beginTurnOf S.bob revealed) (Event.shuffleLibrary S.alice)
        heldByBob = do
          GameEvent.Revealed r <- fmap LoggedEvent.event (PlayerView.Type.witnessedLastTurn (PlayerView.viewFor (Viewpoint.Seat S.bob) after))
          pure (Revealed.card r)
    Spec.assertEqWith s "CR 701.24a no card in alice's library carries the id bob holds from last turn's reveal" (filter (\x -> Foldable.elem x (Game.zoneMembers Zone.Library S.alice after)) heldByBob) []
    Spec.assertEqWith s "bob holds the Giant's id from last turn's reveal" heldByBob [giant]
    Spec.assertEqWith s "the Bears no seat saw keeps its id" (Game.zoneOf bears after) (Just Zone.Library)
  -- The id a move into a library gave a card reaches every seat that witnessed
  -- the move, and so does one a discard or a mill names.
  Spec.describe s "CR 701.24a a card seen going into a library comes out of the shuffle a new object" $ do
    let named event = case event of
          GameEvent.Moved m -> Foldable.toList (Moved.arrivals m)
          GameEvent.Discarded d -> [Discarded.card d]
          GameEvent.Milled m -> Foldable.toList (Milled.cards m)
          _ -> []
        namedToBob gs = foldMap named (witnessedBy S.bob gs)
        followed gs = filter (\oid -> Foldable.elem oid (Game.zoneMembers Zone.Library S.alice gs)) (namedToBob gs)
        libraryNames gs = List.sort (fmap S.nameOf (Maybe.mapMaybe (\x -> Game.cardOf x gs) (Game.zoneMembers Zone.Library S.alice gs)))
        cardNames :: [String] -> [CardName.CardName]
        cardNames = fmap (CardName.MkCardName . Text.pack)
        shuffled = Move.Answer . (\labels -> Answer.MkAnswer (Text.pack "Shuffle") (Reply.Array (fmap (Reply.Text . Text.pack) labels)) False)
    Spec.it s "Elixir of Immortality and the graveyard it shuffles in" $ do
      let mine =
            (S.battlefield S.alice [S.settled "elixir" "Elixir of Immortality", S.settled "m1" "Mountain", S.settled "m2" "Mountain"])
              { Seat.graveyard = Seq.singleton (S.cardSetup "Grizzly Bears"),
                Seat.library = Seq.singleton (S.cardSetup "Island")
              }
          setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.precombatMain
          choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) ["m1", "m2"])}
          script =
            S.turn
              1
              [ S.on S.precombatMain S.alice (S.activateAbility (S.aliasRef "elixir") 0 choices),
                S.on S.precombatMain S.alice Move.Pass,
                S.on S.precombatMain S.alice (shuffled ["Island", "Grizzly Bears", "Elixir of Immortality"])
              ]
      gs <- S.play s registry setup script S.priorityGame
      Spec.assertEqWith s "no card in alice's library carries an id bob saw a card go there under" (followed gs) []
      Spec.assertEqWith s "bob saw both go there" (Foldable.length (filter (\e -> case e of GameEvent.Moved m -> ZoneChange.to (Moved.change m) == Zone.Library; _ -> False) (witnessedBy S.bob gs))) 2
      Spec.assertEqWith s "and both are there" (libraryNames gs) (cardNames ["Elixir of Immortality", "Grizzly Bears", "Island"])
    -- The replacement's shuffle comes before the event naming the card is logged.
    Spec.it s "Progenitus, shuffled in as it is destroyed" $ do
      progenitus <- S.printingOf s registry "Progenitus"
      island <- S.printingOf s registry "Island"
      let (oid, g0) = S.addPermanent progenitus S.alice (snd (S.addLibraryCard island S.alice (Setup.emptyGame S.bothPlayers)))
          gs = S.runPure S.identityAnswer g0 (Event.destroy Settle.none Regenerability.Regenerable [oid])
      Spec.assertEqWith s "no card in alice's library carries an id bob saw" (followed gs) []
      Spec.assertEqWith s "bob saw one card go there" (Foldable.length (namedToBob gs)) 1
      Spec.assertEqWith s "and Progenitus is there" (libraryNames gs) (cardNames ["Island", "Progenitus"])
    Spec.it s "Progenitus, shuffled where it lay as it is milled" $ do
      progenitus <- S.printingOf s registry "Progenitus"
      island <- S.printingOf s registry "Island"
      let g0 = snd (S.addLibraryCard progenitus S.alice (snd (S.addLibraryCard island S.alice (Setup.emptyGame S.bothPlayers))))
          gs = S.runPure S.identityAnswer g0 (Event.millFrom Settle.none S.alice 1)
      Spec.assertEqWith s "no card in alice's library carries an id bob saw" (followed gs) []
      Spec.assertEqWith s "the mill named one card" (Maybe.mapMaybe (\e -> case e of GameEvent.Milled m -> Just (Foldable.length (Milled.cards m)); _ -> Nothing) (witnessedBy S.bob gs)) [1]
      Spec.assertEqWith s "and Progenitus is there" (libraryNames gs) (cardNames ["Island", "Progenitus"])
    -- Milled where it lay, a move nothing logs: only the mill names the new id.
    Spec.it s "a card milled to the bottom under Wheel of Sun and Moon" $ do
      wheel <- S.printingOf s registry "Wheel of Sun and Moon"
      bears <- S.printingOf s registry "Grizzly Bears"
      let (wheelId, g0) = S.addPermanent wheel S.bob (Setup.emptyGame S.bothPlayers)
          g1 = snd (S.addLibraryCard bears S.alice (S.attachTo wheelId (Recipient.ToPlayer S.alice) g0))
          milled = S.runPure S.identityAnswer g1 (Event.millFrom Settle.none S.alice 1)
          gs = S.runPure S.identityAnswer milled (Event.shuffleLibrary S.alice)
      Spec.assertEqWith s "no card in alice's library carries the id the mill named" (followed gs) []
      Spec.assertEqWith s "before the shuffle one did" (Foldable.length (followed milled)) 1
      Spec.assertEqWith s "and the Bears are there" (libraryNames gs) (cardNames ["Grizzly Bears"])
    -- Library of Leng's discard is put on top unseen, but the discard names it.
    Spec.it s "a card Library of Leng put there unseen" $ do
      leng <- S.printingOf s registry "Library of Leng"
      bears <- S.printingOf s registry "Grizzly Bears"
      let (_, g0) = S.addPermanent leng S.alice (Setup.emptyGame S.bothPlayers)
          (oid, g1) = S.addHandCard bears S.alice g0
          accepting :: Prompt.Prompt r -> r
          accepting p = case p of
            Prompt.ChooseRedirect {} -> OptionalDecision.Exercises
            _ -> S.identityAnswer p
          discarded = S.runPure accepting g1 (Event.discardReturning Settle.none DiscardCause.ByEffect Nothing S.alice oid)
          gs = S.runPure S.identityAnswer discarded (Event.shuffleLibrary S.alice)
      Spec.assertEqWith s "no card in alice's library carries the id the discard named" (followed gs) []
      Spec.assertEqWith s "before the shuffle one did" (Foldable.length (followed discarded)) 1
      Spec.assertEqWith s "and the Bears are there" (libraryNames gs) (cardNames ["Grizzly Bears"])
  Spec.describe s "CR 701.24a a card another game showed comes out of the next one's shuffle a new object" $ do
    let -- Every id the seat's view names an arrival by, this game's or an ended one's.
        arrivalsShown pid gs = do
          let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
          GameEvent.Moved m <- fmap LoggedEvent.event (foldMap (Foldable.toList . EndedGame.events) (PlayerView.Type.endedGames view) <> PlayerView.Type.witnessed view)
          arrived <- Foldable.toList (Moved.arrivals m)
          pure (arrived, Set.map (Text.unpack . CardName.unwrap) (ProjectedCharacteristics.names (Moved.characteristics m)))
        namesShown pid gs = foldMap snd (arrivalsShown pid gs)
        followed pid gs = filter (\(oid, _) -> Foldable.elem oid (Game.zoneMembers Zone.Library pid gs)) (arrivalsShown pid gs)
        cards n name = replicate n (S.cardSetup name)
        tapping sources = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) sources)}
        acting = S.on S.precombatMain
        answering prompt reply = Move.Answer (Answer.MkAnswer (Text.pack prompt) reply False)
        shuffling labels = answering "Shuffle" (Reply.Array (fmap (Reply.Text . Text.pack) labels))
        keeping pid = S.on (Turn.firstPhase False) pid (answering "DeclareMulligan" (Reply.Text (Text.pack "Keep")))
        numbered name n = fmap (\x -> if x == 1 then name else name <> "#" <> show x) [1 :: Int .. n]
        inSubgame :: Seq.Seq Timed.Timed -> Seq.Seq Timed.Timed
        inSubgame = fmap (\timed -> timed {Timed.when = (Timed.when timed) {When.depth = 1}})
    -- Alice plays an Island in the subgame and has bob draw from an empty
    -- library, so its final turn shows both cards arriving.
    Spec.it s "CR 730.5 as a subgame ends" $ do
      let mine =
            (S.battlefield S.alice [S.settled "p1" "Plains", S.settled "p2" "Plains"])
              { Seat.hand = Seq.singleton (S.aliased "shahrazad" (S.cardSetup "Shahrazad")),
                Seat.library = Seq.fromList (cards 6 "Island" <> cards 1 "Ancestral Recall")
              }
          setup = S.board (mine :| [(S.playerSetup S.bob) {Seat.library = Seq.fromList (cards 7 "Mountain")}]) S.alice S.precombatMain
          opening = S.on (Turn.firstPhase False) S.alice
          script =
            S.turn
              1
              [ acting S.alice (S.castAction (S.aliasRef "shahrazad") (tapping ["p1", "p2"])),
                acting S.alice Move.Pass,
                acting S.alice (answering "RandomFirstPlayer" (Reply.Text (Text.pack "alice")))
              ]
              <> inSubgame
                ( S.turn
                    1
                    [ opening (shuffling (numbered "Island" 6 <> ["Ancestral Recall"])),
                      opening (shuffling (numbered "Mountain" 7)),
                      keeping S.alice,
                      keeping S.bob,
                      acting S.alice (S.playLand (S.namedRef "Island" 1)),
                      acting S.alice (S.castAction (S.namedRef "Ancestral Recall" 1) Choices.none {Choices.targets = Just [S.seatRef S.bob], Choices.manaSources = Seq.singleton (Just (S.namedRef "Island" 6))}),
                      acting S.alice Move.Pass
                    ]
                )
              <> S.turn
                1
                [ acting S.alice (shuffling (numbered "Island" 6 <> ["Ancestral Recall"])),
                  acting S.alice (shuffling (numbered "Mountain" 7))
                ]
      after <- S.play s registry setup script S.priorityGame
      Spec.assertEqWith s "no card in alice's library carries an id the subgame showed her" (followed S.alice after) []
      Spec.assertEqWith s "the subgame showed her both cards arriving" (Set.isSubsetOf (Set.fromList ["Island", "Ancestral Recall"]) (namesShown S.alice after)) True
      Spec.assertEqWith s "and both are in her library" (Foldable.length (Game.zoneMembers Zone.Library S.alice after)) 7
    -- The Forest goes under the opening hand, so it is still in the library.
    Spec.it s "CR 728.2 as a game restarts" $ do
      let mine =
            (S.battlefield S.alice [(S.settled "karn" "Karn Liberated") {Placement.counters = Map.singleton CounterKind.Loyalty 14}])
              { Seat.hand = Seq.singleton (S.aliased "forest" (S.cardSetup "Forest")),
                Seat.library = Seq.fromList (cards 8 "Island")
              }
          setup = S.board (mine :| [(S.playerSetup S.bob) {Seat.library = Seq.fromList (cards 8 "Mountain")}]) S.alice S.precombatMain
          opening = S.on (Turn.firstPhase False) S.alice
          script =
            S.turn
              1
              [ acting S.alice (S.playLand (S.aliasRef "forest")),
                acting S.alice (S.activateAbility (S.aliasRef "karn") 2 Choices.none),
                acting S.alice Move.Pass,
                opening (shuffling (numbered "Island" 8 <> ["Forest", "Karn Liberated"])),
                opening (shuffling (numbered "Mountain" 8)),
                keeping S.alice,
                keeping S.bob
              ]
      after <- S.play s registry setup script S.priorityGame
      Spec.assertEqWith s "no card in alice's library carries an id the restarted game showed her" (followed S.alice after) []
      Spec.assertEqWith s "the restarted game showed her the Forest arriving" (Set.member "Forest" (namesShown S.alice after)) True
      Spec.assertEqWith s "and it is in her library, under the hand she drew" (Foldable.length (Game.zoneMembers Zone.Library S.alice after)) 3
    -- The Giant never leaves alice's library: revealed there before the restart,
    -- it is last into the new one, under the hand she draws.
    Spec.it s "CR 728.2 as a game restarts, from a library that showed it" $ do
      mountain <- S.printingOf s registry "Mountain"
      giantCard <- S.printingOf s registry "Hill Giant"
      let stocked pid gs = Foldable.foldl' (\g _ -> snd (S.addLibraryCard mountain pid g)) gs [1 :: Int .. 7]
          (giant, built) = S.addLibraryCard giantCard S.alice (stocked S.bob (stocked S.alice (Setup.emptyGame S.bothPlayers)))
          after = S.runPure S.identityAnswer built (Event.reveal RevealCause.Ordinary S.alice giant >> Setup.restartGame S.performer Set.empty S.alice)
          heldByBob = do
            GameEvent.Revealed r <- fmap LoggedEvent.event (foldMap (Foldable.toList . EndedGame.events) (PlayerView.Type.endedGames (PlayerView.viewFor (Viewpoint.Seat S.bob) after)))
            pure (Revealed.card r)
      Spec.assertEqWith s "no card in alice's library carries the id bob holds from the restarted game's reveal" (filter (\x -> Foldable.elem x (Game.zoneMembers Zone.Library S.alice after)) heldByBob) []
      Spec.assertEqWith s "bob holds the Giant's id from that reveal" heldByBob [giant]
      Spec.assertEqWith s "and one card is left in her library" (Foldable.length (Game.zoneMembers Zone.Library S.alice after)) 1
  Spec.describe s "CR 400.2 / 400.7 another seat's hand shows the cards seen in it earlier" $ do
    let blue = ManaType.Colored Color.Blue
        cardNamed = CardName.MkCardName . Text.pack
        knownTo pid gs = foldMap SeatView.knownHand (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat pid) gs))
        namesKnown pid gs = foldMap (foldMap (fmap (Text.unpack . CardName.unwrap) . Set.toList . ProjectedCharacteristics.names) . ObjectView.characteristics) (knownTo pid gs)
        seenNow pid gs = fmap SeatView.hand (seatOf S.bob (PlayerView.viewFor (Viewpoint.Seat pid) gs))
        stock pid = (S.playerSetup pid) {Seat.library = Seq.fromList (replicate 3 (S.cardSetup "Island"))}
        acting = S.on S.precombatMain
        casting ref targets = S.castAction (S.aliasRef ref) Choices.none {Choices.targets = Just targets}
        choosing prompt ref = Move.Answer (Answer.MkAnswer (Text.pack prompt) (Reply.Text (Text.pack ref)) False)
        -- Leashling's cost puts a card from bob's hand on his library, unseen.
        puttingBack ref = [acting S.alice Move.Pass, acting S.bob (choosing "ChooseCardInHand" ref), acting S.bob (S.activateAction (S.aliasRef "leashling") Choices.none)]
        played seats script = S.play s registry (S.board seats S.alice S.precombatMain) (S.turn 1 script) S.priorityGame
        -- Alice's Duress takes the Bolt out of bob's four cards.
        duress script =
          played
            ( (stock S.alice) {Seat.hand = Seq.singleton (S.aliased "duress" (S.cardSetup "Duress")), Seat.manaPool = [ManaType.Colored Color.Black]}
                :| [ (stock S.bob)
                       { Seat.hand = Seq.fromList [S.aliased "bears" (S.cardSetup "Grizzly Bears"), S.aliased "shock" (S.cardSetup "Shock"), S.aliased "bolt" (S.cardSetup "Lightning Bolt"), S.aliased "giant" (S.cardSetup "Hill Giant")],
                         Seat.battlefield = Seq.singleton (S.settled "leashling" "Leashling"),
                         Seat.manaPool = [ManaType.Colored Color.Red]
                       }
                   ]
            )
            ([acting S.alice (S.castAction (S.aliasRef "duress") Choices.none), acting S.alice Move.Pass, acting S.bob Move.Pass, acting S.alice (choosing "ChooseCardFromAmong" "$bolt")] <> script)
        -- Alice returns bob's Viper and Giant to a hand holding a card she has
        -- not seen.
        unsummon script =
          played
            ( (stock S.alice) {Seat.hand = Seq.fromList [S.aliased "first" (S.cardSetup "Unsummon"), S.aliased "second" (S.cardSetup "Unsummon")], Seat.manaPool = [blue, blue]}
                :| [ (stock S.bob)
                       { Seat.hand = Seq.singleton (S.aliased "bears" (S.cardSetup "Grizzly Bears")),
                         Seat.battlefield = Seq.fromList [S.settled "leashling" "Leashling", S.settled "viper" "Ambush Viper", S.settled "giant" "Hill Giant"],
                         Seat.manaPool = [ManaType.Colored Color.Green, ManaType.Colored Color.Green]
                       }
                   ]
            )
            ([acting S.alice (casting "first" [S.aliasRef "viper"]), acting S.alice Move.Pass, acting S.bob Move.Pass, acting S.alice (casting "second" [S.aliasRef "giant"]), acting S.alice Move.Pass, acting S.bob Move.Pass] <> script)
    Spec.it s "CR 701.20a the cards Duress left, once it has finished" $ do
      gs <- duress []
      Spec.assertEqWith s "none seen now" (seenNow S.alice gs) (Just [])
      Spec.assertEqWith s "the three left are known" (List.sort (namesKnown S.alice gs)) ["Grizzly Bears", "Hill Giant", "Shock"]
      Spec.assertEqWith s "as the cards in the hand" (Set.fromList (fmap ObjectView.object (knownTo S.alice gs))) (Set.fromList (Game.zoneMembers Zone.Hand S.bob gs))
      Spec.assertEqWith s "bob's own hand needs no memory" (knownTo S.bob gs) []
      Foldable.for_ [Viewpoint.Public, Viewpoint.EverySeat, Viewpoint.Everything] $ \viewpoint ->
        Spec.assertEqWith s (show viewpoint <> " remembers nothing") (foldMap SeatView.knownHand (PlayerView.Type.seats (PlayerView.viewFor viewpoint gs))) []
    Spec.it s "CR 701.20a still known on a later turn" $ do
      gs <- duress []
      let later = S.withLastTurn Seq.empty (S.withLastTurn (TurnRegisters.events (GameState.turn gs)) (Game.overTurn (\registers -> registers {TurnRegisters.events = Seq.empty}) gs))
      Spec.assertEqWith s "the same cards" (knownTo S.alice later) (knownTo S.alice gs)
    Spec.it s "a card conjured into the hand is not known, and leaves the others known" $ do
      gs <- duress []
      piker <- S.printingOf s registry "Goblin Piker"
      let after = S.runPure S.identityAnswer gs (Mint.conjure S.bob (Printing.card piker) Nothing Zone.Hand LibraryPosition.defaultValue Nothing)
      Spec.assertEqWith s "bob holds four cards" (Foldable.length (Game.zoneMembers Zone.Hand S.bob after)) 4
      Spec.assertEqWith s "the three left are known" (List.sort (namesKnown S.alice after)) ["Grizzly Bears", "Hill Giant", "Shock"]
    Spec.it s "CR 400.2 the creatures Unsummon returned, and not the card already there" $ do
      gs <- unsummon []
      Spec.assertEqWith s "none seen now" (seenNow S.alice gs) (Just [])
      Spec.assertEqWith s "the two returned are known" (List.sort (namesKnown S.alice gs)) ["Ambush Viper", "Hill Giant"]
      other <- S.printingOf s registry "Mindslaver"
      Spec.assertEqWith s "as they were seen, whatever changed unseen since" (knownTo S.alice (perturbed other (Viewpoint.Seat S.alice) gs)) (knownTo S.alice gs)
    Spec.it s "CR 601.2a a known card cast goes, and the others stay" $ do
      afterDuress <- duress [acting S.alice Move.Pass, acting S.bob (casting "shock" [S.seatRef S.alice])]
      Spec.assertEqWith s "bob cast his Shock" (fmap Player.life (Map.lookup S.alice (GameState.players afterDuress))) (Just 18)
      Spec.assertEqWith s "after Duress" (List.sort (namesKnown S.alice afterDuress)) ["Grizzly Bears", "Hill Giant"]
      afterUnsummon <- unsummon [acting S.alice Move.Pass, acting S.bob (S.castAction (S.namedRef "Ambush Viper" 1) Choices.none)]
      Spec.assertEqWith s "after Unsummon" (namesKnown S.alice afterUnsummon) ["Hill Giant"]
    Spec.it s "CR 400.2 / 401.2 a card put back unseen leaves nothing known, whichever it was" $ do
      -- Leashling itself then returns to the hand in the open, known anew.
      duressBears <- duress (puttingBack "$bears")
      duressGiant <- duress (puttingBack "$giant")
      unsummonKnown <- unsummon (puttingBack "Hill Giant")
      unsummonUnknown <- unsummon (puttingBack "$bears")
      let topOf gs = foldMap (\oid -> Projection.namesOf oid gs) (take 1 (Game.zoneMembers Zone.Library S.bob gs))
      Spec.assertEqWith s "the cards put back" (fmap topOf [duressBears, duressGiant, unsummonKnown, unsummonUnknown]) (fmap (Set.singleton . cardNamed) ["Grizzly Bears", "Hill Giant", "Hill Giant", "Grizzly Bears"])
      Spec.assertEqWith s "a known card and an unknown one, alike" (knownTo S.alice unsummonKnown) (knownTo S.alice unsummonUnknown)
      Spec.assertEqWith s "one known card and another, alike" (knownTo S.alice duressBears) (knownTo S.alice duressGiant)
      Spec.assertEqWith s "only what came since is known" (fmap (namesKnown S.alice) [duressBears, unsummonKnown]) [["Leashling"], ["Leashling"]]
    Spec.it s "CR 701.20e the cards Peek showed, to the player who looked alone" $ do
      gs <-
        played
          ( (stock S.alice) {Seat.hand = Seq.singleton (S.aliased "peek" (S.cardSetup "Peek")), Seat.manaPool = [blue]}
              :| [(stock S.bob) {Seat.hand = Seq.fromList [S.cardSetup "Hill Giant", S.cardSetup "Shock"]}, stock S.carol]
          )
          [acting S.alice (casting "peek" [S.seatRef S.bob])]
      Spec.assertEqWith s "alice" (List.sort (namesKnown S.alice gs)) ["Hill Giant", "Shock"]
      Spec.assertEqWith s "carol" (knownTo S.carol gs) []
      Spec.assertEqWith s "the Island alice drew unseen, to bob" (fmap SeatView.knownHand (seatOf S.alice (PlayerView.viewFor (Viewpoint.Seat S.bob) gs))) (Just [])
    -- Alice's Telepathy shows bob's Giant and Shock until his Demystify.
    let telepathy =
          played
            ( (stock S.alice) {Seat.battlefield = Seq.singleton (S.settled "telepathy" "Telepathy")}
                :| [ (stock S.bob)
                       { Seat.hand = Seq.fromList [S.aliased "demystify" (S.cardSetup "Demystify"), S.aliased "mists" (S.cardSetup "Reach Through Mists"), S.aliased "giant" (S.cardSetup "Hill Giant"), S.aliased "shock" (S.cardSetup "Shock")],
                         Seat.library = Seq.fromList [S.cardSetup "Lava Axe", S.cardSetup "Island"],
                         Seat.battlefield = Seq.singleton (S.settled "leashling" "Leashling"),
                         Seat.manaPool = [ManaType.Colored Color.White, blue]
                       },
                     stock S.carol
                   ]
            )
        demystify = [acting S.alice Move.Pass, acting S.bob (S.castAction (S.aliasRef "demystify") Choices.none), acting S.bob Move.Pass]
        reach = [acting S.alice Move.Pass, acting S.bob (S.castAction (S.aliasRef "mists") Choices.none), acting S.bob Move.Pass]
    Spec.it s "CR 701.20a the cards Telepathy showed, to every player, once it is destroyed" $ do
      before <- telepathy []
      Spec.assertEqWith s "seen while it stands, so not also remembered" (fmap Foldable.length (seenNow S.alice before), knownTo S.alice before) (Just 4, [])
      gs <- telepathy demystify
      Spec.assertEqWith s "none seen now" (seenNow S.alice gs) (Just [])
      Foldable.for_ [S.alice, S.carol] $ \pid ->
        Spec.assertEqWith s "the three left are known" (List.sort (namesKnown pid gs)) ["Hill Giant", "Reach Through Mists", "Shock"]
      Spec.assertEqWith s "as the cards in the hand" (Set.fromList (fmap ObjectView.object (knownTo S.alice gs))) (Set.fromList (Game.zoneMembers Zone.Hand S.bob gs))
      other <- S.printingOf s registry "Mindslaver"
      Spec.assertEqWith s "as they were seen, whatever changed unseen since" (knownTo S.alice (perturbed other (Viewpoint.Seat S.alice) gs)) (knownTo S.alice gs)
    Spec.it s "CR 400.2 a card drawn under Telepathy is known once it is destroyed, and one drawn after is not" $ do
      drawnBefore <- telepathy (reach <> demystify)
      drawnAfter <- telepathy (demystify <> reach)
      Spec.assertEqWith s "drawn before" (List.sort (namesKnown S.alice drawnBefore)) ["Hill Giant", "Lava Axe", "Shock"]
      Spec.assertEqWith s "drawn after" (List.sort (namesKnown S.alice drawnAfter)) ["Hill Giant", "Shock"]
      Spec.assertEqWith s "the control: three cards held either way" (fmap (Foldable.length . Game.zoneMembers Zone.Hand S.bob) [drawnBefore, drawnAfter]) [3, 3]
    Spec.it s "CR 400.2 / 401.2 a card put back unseen after Telepathy leaves nothing known, whichever it was" $ do
      giant <- telepathy (demystify <> puttingBack "$giant")
      shock <- telepathy (demystify <> puttingBack "$shock")
      Spec.assertEqWith s "only what came since is known" (fmap (namesKnown S.alice) [giant, shock]) [["Leashling"], ["Leashling"]]
      Spec.assertEqWith s "one card and another, alike" (knownTo S.alice giant) (knownTo S.alice shock)
    -- Alice's Mindslaver has her play bob's turn 2, on which she puts his Bears
    -- back with Leashling: a move only the two of them see whole.
    Spec.it s "CR 724.4 the cards seen by controlling their owner, to the controller alone, once the turn ends" $ do
      let slaver =
            S.board
              ( (stock S.alice) {Seat.battlefield = Seq.singleton (S.settled "slaver" "Mindslaver"), Seat.manaPool = [blue, blue, blue, blue]}
                  :| [ (stock S.bob)
                         { Seat.hand = Seq.fromList [S.aliased "bears" (S.cardSetup "Grizzly Bears"), S.aliased "giant" (S.cardSetup "Hill Giant")],
                           Seat.battlefield = Seq.singleton (S.settled "leashling" "Leashling")
                         },
                       stock S.carol
                     ]
              )
              S.alice
              S.precombatMain
          script =
            S.turn 1 [acting S.alice (S.activateAction (S.aliasRef "slaver") Choices.none {Choices.targets = Just [S.seatRef S.bob]})]
              <> S.turn 2 [acting S.alice (choosing "ChooseCardInHand" "$bears"), acting S.alice (S.activateAction (S.aliasRef "leashling") Choices.none)]
          throughTurn number = do
            now <- State.gets (TurnRegisters.turnNumber . GameState.turn)
            Monad.when (now <= number) (Engine.runStep *> throughTurn number)
      gs <- S.play s registry slaver script (throughTurn 2)
      Spec.assertEqWith s "none seen now" (seenNow S.alice gs) (Just [])
      Spec.assertEqWith s "alice knows the hand she played" (List.sort (namesKnown S.alice gs)) ["Hill Giant", "Island", "Leashling"]
      Spec.assertEqWith s "carol only the card returned in the open" (namesKnown S.carol gs) ["Leashling"]
    Spec.it s "CR 800.4a / 730.4a a hidden card leaving the game from another hand leaves this one known, and from this one nothing" $ do
      built <-
        S.buildBoardOrFail s registry $
          S.board
            (stock S.alice :| [(stock S.bob) {Seat.hand = Seq.fromList [S.aliased "giant" (S.cardSetup "Hill Giant"), S.aliased "shock" (S.cardSetup "Shock")]}, (stock S.carol) {Seat.hand = Seq.singleton (S.cardSetup "Lava Axe")}])
            S.alice
            S.precombatMain
      let labelled name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
      giant <- labelled "giant"
      shock <- labelled "shock"
      let (_, shown) = Engine.runGamePure S.identityAnswer (Staged.state built) (Event.reveal RevealCause.Ordinary S.bob giant)
          -- What a subgame bringing the Shock in records (Parun.Engine.Setup).
          leaving = LoggedEvent.MkLoggedEvent {LoggedEvent.group = EventGroup.first, LoggedEvent.event = GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame shock Zone.Hand GameExit.IntoSubgame False), LoggedEvent.audience = Nothing}
          gone = Game.overTurn (\registers -> registers {TurnRegisters.events = TurnRegisters.events registers |> leaving}) shown
          known gs = fmap ObjectView.object (knownTo S.carol gs)
          knownToAlice gs = fmap ObjectView.object (knownTo S.alice gs)
      Spec.assertEqWith s "the control: known to both" (known (settledReveals shown), knownToAlice (settledReveals shown)) ([giant], [giant])
      Spec.assertEqWith s "carol concedes, her hand unseen" (knownToAlice (S.departs Departure.Type.Conceded S.carol (settledReveals shown))) [giant]
      Spec.assertEqWith s "bob's Shock leaves unseen" (known (settledReveals gone)) []
    Spec.describe s "CR 400.2 one of two identical cards leaving" $ do
      -- Bob's hand, seen by alice's Peek. His Reach Through Mists then draws
      -- the top of his library unseen, and her second Peek is there to look again.
      let red = ManaType.Colored Color.Red
          peeked hand library script =
            played
              ( (stock S.alice) {Seat.hand = Seq.fromList [S.aliased "peek" (S.cardSetup "Peek"), S.aliased "again" (S.cardSetup "Peek")], Seat.library = Seq.fromList (replicate 3 (S.cardSetup "Island")), Seat.manaPool = [blue, blue]}
                  :| [ (stock S.bob)
                         { Seat.hand = Seq.fromList (fmap labelledCard hand <> [S.aliased "mists" (S.cardSetup "Reach Through Mists")]),
                           Seat.library = Seq.fromList (fmap labelledCard library <> [S.cardSetup "Island", S.cardSetup "Island"]),
                           Seat.manaPool = [blue, red, red]
                         }
                     ]
              )
              ([acting S.alice (casting "peek" [S.seatRef S.bob]), acting S.alice Move.Pass, acting S.bob Move.Pass] <> script)
          labelledCard (label, name) = S.aliased label (S.cardSetup name)
          drawing = drawingWith unassisted
          drawingWith choices = [acting S.alice Move.Pass, acting S.bob (S.castAction (S.aliasRef "mists") choices), acting S.bob Move.Pass, acting S.alice Move.Pass, acting S.alice Move.Pass]
          -- Pays from the pool, declining the Guides' mana.
          unassisted = Choices.none {Choices.manaSources = Seq.singleton Nothing}
          exiling label = [acting S.bob (Move.Take (Taking.MkTaking (Text.pack ("ActivateManaAbility " <> label)) Choices.none))]
          guide label = (label, "Elvish Spirit Guide")
      Spec.it s "a Guide seen and one drawn since: none is known, whichever is exiled" $ do
        before <- peeked (fmap guide ["seen"]) (fmap guide ["drawn"]) drawing
        Spec.assertEqWith s "the control: one known of two held" (namesKnown S.alice before, Foldable.length (Game.zoneMembers Zone.Hand S.bob before)) (["Elvish Spirit Guide"], 2)
        seen <- peeked (fmap guide ["seen"]) (fmap guide ["drawn"]) (drawing <> exiling "$seen")
        drawn <- peeked (fmap guide ["seen"]) (fmap guide ["drawn"]) (drawing <> exiling "Elvish Spirit Guide#2")
        Spec.assertEqWith s "one of the two exiled" (fmap (\gs -> (Foldable.length (Game.zoneMembers Zone.Hand S.bob gs), Foldable.length (Game.zoneMembers Zone.Exile S.bob gs))) [seen, drawn]) [(1, 1), (1, 1)]
        Spec.assertEqWith s "the seen one and the drawn one" (fmap (namesKnown S.alice) [seen, drawn]) [[], []]
      Spec.it s "a card seen and one drawn since: none is known, whichever is cycled" $ do
        -- CR 602.2a: cycling reveals the card first.
        let wraith label = (label, "Street Wraith")
            cycled number = peeked [wraith "seen"] [wraith "drawn"] (drawingWith Choices.none <> [acting S.bob (S.activateAction (S.namedRef "Street Wraith" number) Choices.none)])
        after <- traverse cycled [1, 2]
        Spec.assertEqWith s "one held, one cycled" (fmap (\gs -> (Foldable.length (filter (\oid -> Projection.namesOf oid gs == Set.singleton (cardNamed "Street Wraith")) (Game.zoneMembers Zone.Hand S.bob gs)), Foldable.length (filter (\oid -> Projection.namesOf oid gs == Set.singleton (cardNamed "Street Wraith")) (Game.zoneMembers Zone.Graveyard S.bob gs)))) after) [(1, 1), (1, 1)]
        Spec.assertEqWith s "the seen one and the drawn one" (fmap (namesKnown S.alice) after) [[], []]
      Spec.it s "two seen together and one drawn since: one is known, whichever is exiled" $ do
        let left label = peeked (fmap guide ["first", "second"]) (fmap guide ["drawn"]) (drawing <> exiling label)
        after <- traverse left ["$first", "$second", "Elvish Spirit Guide#3"]
        Spec.assertEqWith s "one known of two held" (fmap (\gs -> (namesKnown S.alice gs, Foldable.length (Game.zoneMembers Zone.Hand S.bob gs))) after) (replicate 3 (["Elvish Spirit Guide"], 2))
      Spec.it s "a copy seen after the other left is known" $ do
        gs <- peeked (fmap guide ["seen"]) (fmap guide ["drawn"]) (drawing <> exiling "$seen" <> [acting S.bob Move.Pass, acting S.alice (casting "again" [S.seatRef S.bob]), acting S.alice Move.Pass, acting S.bob Move.Pass])
        Spec.assertEqWith s "known" (namesKnown S.alice gs) ["Elvish Spirit Guide"]
      Spec.it s "a different card leaving takes nothing from it" $ do
        gs <- peeked (fmap guide ["seen"]) [("bolt", "Lightning Bolt")] (drawing <> [acting S.bob (S.castAction (S.namedRef "Lightning Bolt" 1) unassisted {Choices.targets = Just [S.seatRef S.alice]})])
        Spec.assertEqWith s "known" (namesKnown S.alice gs) ["Elvish Spirit Guide"]
      Spec.it s "CR 702.94a a copy revealed as it is drawn is a second one" $ do
        let wrath label = (label, "Thunderous Wrath")
            answering prompt reply = acting S.bob (Move.Answer (Answer.MkAnswer (Text.pack prompt) (Reply.Text (Text.pack reply)) False))
        gs <- peeked [wrath "seen"] [wrath "drawn"] [acting S.alice Move.Pass, answering "OfferedMiracleReveal" "Exercises", acting S.bob (S.castAction (S.aliasRef "mists") Choices.none), acting S.bob Move.Pass, acting S.alice Move.Pass, acting S.alice Move.Pass, answering "OfferedCast" "Declines"]
        Spec.assertEqWith s "both" (Foldable.length (filter (== "Thunderous Wrath") (namesKnown S.alice (settledReveals gs)))) 2
      -- Alice's Telepathy shows two Guides until bob's Demystify; the third he
      -- draws unseen.
      Spec.it s "two shown by Telepathy: one is known, whichever is exiled" $ do
        let shown label =
              played
                ( (stock S.alice) {Seat.battlefield = Seq.singleton (S.settled "telepathy" "Telepathy")}
                    :| [ (stock S.bob)
                           { Seat.hand = Seq.fromList (fmap (labelledCard . guide) ["first", "second"] <> [S.aliased "demystify" (S.cardSetup "Demystify"), S.aliased "mists" (S.cardSetup "Reach Through Mists")]),
                             Seat.library = Seq.fromList (fmap (labelledCard . guide) ["drawn"] <> [S.cardSetup "Island"]),
                             Seat.manaPool = [ManaType.Colored Color.White, blue]
                           }
                       ]
                )
                ([acting S.alice Move.Pass, acting S.bob (S.castAction (S.aliasRef "demystify") unassisted), acting S.bob Move.Pass] <> drawing <> exiling label)
        after <- traverse shown ["$first", "$second", "Elvish Spirit Guide#3"]
        Spec.assertEqWith s "one known of two held" (fmap (\gs -> (namesKnown S.alice gs, Foldable.length (Game.zoneMembers Zone.Hand S.bob gs))) after) (replicate 3 (["Elvish Spirit Guide"], 2))
      -- Alice's Painter's Servant, naming blue, enters between the look and
      -- the departure, and bob's Guides leave blue.
      let servant script =
            played
              ( (stock S.alice)
                  { Seat.hand = Seq.fromList [S.aliased "peek" (S.cardSetup "Peek"), S.aliased "servant" (S.cardSetup "Painter's Servant"), S.aliased "unsummon" (S.cardSetup "Unsummon")],
                    Seat.manaPool = [blue, blue, blue, blue]
                  }
                  :| [ (stock S.bob)
                         { Seat.hand = Seq.fromList [labelledCard (guide "seen"), S.aliased "mists" (S.cardSetup "Reach Through Mists")],
                           Seat.library = Seq.fromList [labelledCard (guide "drawn"), S.cardSetup "Island"],
                           Seat.battlefield = Seq.singleton (S.settled "returned" "Elvish Spirit Guide"),
                           Seat.manaPool = [blue]
                         }
                     ]
              )
              ( [acting S.alice (casting "peek" [S.seatRef S.bob]), acting S.alice Move.Pass, acting S.bob Move.Pass]
                  <> [acting S.alice (S.castAction (S.aliasRef "servant") Choices.none), acting S.alice Move.Pass, acting S.bob Move.Pass, acting S.alice (choosing "ChooseColor" "Blue")]
                  <> script
              )
          exiledColors gs = fmap (\oid -> Projection.colorsOf oid gs) (Game.zoneMembers Zone.Exile S.bob gs)
          green = Color.Green
      Spec.it s "a Guide seen and one drawn since, turned blue: none is known, whichever is exiled" $ do
        before <- servant drawing
        Spec.assertEqWith s "the control: one known" (namesKnown S.alice before) ["Elvish Spirit Guide"]
        after <- traverse (\label -> servant (drawing <> exiling label)) ["$seen", "Elvish Spirit Guide#3"]
        Spec.assertEqWith s "the one exiled is blue" (fmap exiledColors after) (replicate 2 [Set.fromList [Color.Blue, green]])
        Spec.assertEqWith s "the seen one and the drawn one" (fmap (namesKnown S.alice) after) [[], []]
      Spec.it s "a Guide seen before it turned blue and one after: the one left looks the same, whichever is exiled" $ do
        let returning = [acting S.alice (casting "unsummon" [S.aliasRef "returned"]), acting S.alice Move.Pass, acting S.bob Move.Pass]
            colorsKnown gs = do
              known <- Maybe.mapMaybe ObjectView.characteristics (knownTo S.alice gs)
              Monad.guard (ProjectedCharacteristics.names known == Set.singleton (cardNamed "Elvish Spirit Guide"))
              pure (ProjectedCharacteristics.colors known)
        before <- servant returning
        Spec.assertEqWith s "the control: two known, seen apart" (Set.fromList (colorsKnown before)) (Set.fromList [Set.singleton green, Set.fromList [Color.Blue, green]])
        after <- traverse (\label -> servant (returning <> [acting S.alice Move.Pass] <> exiling label)) ["$seen", "Elvish Spirit Guide#3"]
        Spec.assertEqWith s "one left" (fmap (Foldable.length . colorsKnown) after) [1, 1]
        Spec.assertEqWith s "last seen alike" (Foldable.length (Set.fromList (fmap colorsKnown after))) 1
      -- Bob's Volatile Rift perpetually pumps each Guide he draws, unseen.
      let rift script =
            played
              ( (stock S.alice) {Seat.hand = Seq.fromList [S.aliased "peek" (S.cardSetup "Peek"), S.aliased "unsummon" (S.cardSetup "Unsummon")], Seat.manaPool = [blue, blue]}
                  :| [ (stock S.bob)
                         { Seat.hand = Seq.fromList (fmap (\label -> S.aliased label (S.cardSetup "Reach Through Mists")) ["mists", "more"]),
                           Seat.library = Seq.fromList (fmap S.cardSetup ["Elvish Spirit Guide", "Elvish Spirit Guide", "Island"]),
                           Seat.battlefield = Seq.fromList [S.settled "rift" "Volatile Rift", S.settled "returned" "Elvish Spirit Guide"],
                           Seat.manaPool = [blue, blue]
                         }
                     ]
              )
              ([acting S.alice Move.Pass] <> script)
          -- The spell resolves, then the Rift's trigger.
          pumped ref choices = [acting S.bob (S.castAction (S.aliasRef ref) choices), acting S.bob Move.Pass, acting S.alice Move.Pass, acting S.alice Move.Pass, acting S.bob Move.Pass]
          powersExiled gs = fmap (\oid -> Projection.powerOf oid gs) (Game.zoneMembers Zone.Exile S.bob gs)
      Spec.it s "a Guide seen pumped and one pumped alike since: none is known, whichever is exiled" $ do
        after <- traverse (\label -> rift (pumped "mists" Choices.none <> [acting S.alice (casting "peek" [S.seatRef S.bob]), acting S.alice Move.Pass, acting S.bob Move.Pass, acting S.alice Move.Pass] <> pumped "more" unassisted <> [acting S.alice Move.Pass] <> exiling label)) ["Elvish Spirit Guide#2", "Elvish Spirit Guide#3"]
        Spec.assertEqWith s "the one exiled is pumped" (fmap powersExiled after) [[Just 4], [Just 4]]
        Spec.assertEqWith s "the seen one and the other" (fmap (filter (== "Elvish Spirit Guide") . namesKnown S.alice) after) [[], []]
      Spec.it s "a Guide seen unchanged is known still as one pumped before leaves" $ do
        after <- traverse (\label -> rift (pumped "mists" Choices.none <> [acting S.alice (S.castAction (S.aliasRef "unsummon") Choices.none), acting S.alice Move.Pass, acting S.bob Move.Pass, acting S.alice Move.Pass] <> exiling label)) ["Elvish Spirit Guide#2", "Elvish Spirit Guide#3"]
        Spec.assertEqWith s "the pumped one, then the seen one" (fmap (namesKnown S.alice) after) [["Elvish Spirit Guide"], []]
      -- Bob's Piker perpetually costs {1} more for alice's Lumbering Lightshield
      -- before her Peek shows it; her Servant then turns it blue, and bob draws
      -- its twin.
      Spec.it s "a Piker seen perpetually changed is known still as its twin leaves, blue or not" $ do
        let throughTurn number = do
              now <- State.gets (TurnRegisters.turnNumber . GameState.turn)
              Monad.when (now <= number) (Engine.runStep *> throughTurn number)
            land = Just . S.aliasRef
            paying choices sources = choices {Choices.manaSources = Seq.fromList sources}
            resolving = [acting S.alice Move.Pass, acting S.bob Move.Pass]
            entering = [acting S.alice (S.castAction (S.aliasRef "servant") (paying Choices.none (fmap land ["p3", "p4"])))] <> resolving <> [acting S.alice (choosing "ChooseColor" "Blue")]
            lightshield servants ref mana =
              S.play
                s
                registry
                ( S.board
                    ( (stock S.alice)
                        { Seat.hand = Seq.fromList [S.aliased "shield" (S.cardSetup "Lumbering Lightshield"), S.aliased "peek" (S.cardSetup "Peek"), S.aliased "servant" (S.cardSetup "Painter's Servant")],
                          Seat.battlefield = Seq.fromList (S.settled "island" "Island" : fmap (\label -> S.settled label "Plains") ["p1", "p2", "p3", "p4"])
                        }
                        :| [ (stock S.bob)
                               { Seat.battlefield = Seq.fromList (fmap (\label -> S.settled label "Mountain") ["m1", "m2", "m3"]),
                                 Seat.hand = Seq.singleton (S.aliased "taxed" (S.cardSetup "Goblin Piker")),
                                 Seat.library = Seq.fromList (S.cardSetup "Goblin Piker" : replicate 3 (S.cardSetup "Island"))
                               }
                           ]
                    )
                    S.alice
                    S.precombatMain
                )
                ( S.turn 1 ([acting S.alice (S.castAction (S.aliasRef "shield") (paying Choices.none [land "p1", land "p2", Nothing]))] <> resolving <> resolving <> [acting S.alice (S.castAction (S.aliasRef "peek") (paying Choices.none {Choices.targets = Just [S.seatRef S.bob]} [land "island", Nothing]))] <> resolving <> (if servants then entering else []))
                    <> S.turn 2 [acting S.bob (S.castAction ref (paying Choices.none mana))]
                )
                (throughTurn 2)
        Foldable.for_ [False, True] $ \servants -> do
          twin <- lightshield servants (S.namedRef "Goblin Piker" 2) [land "m1", land "m2", Nothing]
          taxed <- lightshield servants (S.aliasRef "taxed") (fmap land ["m1", "m2", "m3"])
          Spec.assertEqWith s ("the twin cast, then the one shown; the Servant out: " <> show servants) (fmap (namesKnown S.alice) [twin, taxed]) [["Goblin Piker"], []]
      Spec.it s "another printing leaving takes nothing from it" $ do
        base <- S.printingOf s registry "Elvish Spirit Guide"
        let printedAt set number = base {Printing.identity = Just (PrintingIdentity.MkPrintingIdentity (Text.pack set) (Text.pack number))}
            (seen, g1) = S.addHandCard (printedAt "ALL" "89") S.bob (Setup.emptyGame S.bothPlayers)
            (_, shown) = Engine.runGamePure S.identityAnswer g1 (Event.reveal RevealCause.Ordinary S.bob seen)
            leaving printing =
              let (drawn, g2) = S.addHandCard printing S.bob shown
               in S.runPure S.identityAnswer g2 (Event.changeZone Settle.none drawn Zone.Exile)
        Spec.assertEqWith s "the other printing, and the same one" (fmap (namesKnown S.alice . leaving) [printedAt "DMR" "157", printedAt "ALL" "89"]) [["Elvish Spirit Guide"], []]
    Spec.it s "CR 713.8 both cards of a melded permanent returned to a hand, each by its own face" $ do
      rats <- S.printingOf s registry "Graf Rats"
      scavengers <- S.printingOf s registry "Midnight Scavengers"
      let (_, g1) = S.addPermanent rats S.bob (Setup.emptyGame S.bothPlayers)
          (_, g2) = S.addPermanent scavengers S.bob g1
          atCombat = Game.overTurn (\registers -> registers {TurnRegisters.phase = Phase.Combat CombatStep.BeginningOfCombat, TurnRegisters.activePlayer = S.bob, TurnRegisters.priority = Just S.bob}) g2
          melded = S.runPure S.identityAnswer atCombat (Engine.runStep >> Engine.priorityLoop)
          hosts = Game.zoneMembers Zone.Battlefield S.bob melded
          gs = S.runPure S.identityAnswer melded (Foldable.for_ hosts (\oid -> Event.changeZone Settle.none oid Zone.Hand))
      Spec.assertEqWith s "one permanent" (fmap (\oid -> Projection.namesOf oid melded) hosts) [Set.singleton (cardNamed "Chittering Host")]
      Spec.assertEqWith s "two known cards" (List.sort (namesKnown S.alice gs)) ["Graf Rats", "Midnight Scavengers"]
  Spec.it s "CR 700.3 Curator of Destinies's face-up pile is seen moving to the hand, and its face-down pile is not" $ do
    let islands = fmap (\n -> "i" <> show n) [1 :: Int .. 6]
        mine =
          (S.battlefield S.alice (fmap (\x -> S.settled x "Island") islands))
            { Seat.hand = Seq.singleton (S.aliased "curator" (S.cardSetup "Curator of Destinies")),
              Seat.library = Seq.fromList [S.aliased "piker" (S.cardSetup "Goblin Piker"), S.aliased "giant" (S.cardSetup "Hill Giant")]
            }
        setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) islands)}
        answering prompt label = Move.Answer (Answer.MkAnswer (Text.pack prompt) (Reply.Array [Reply.Text (Text.pack label)]) False)
        taking label =
          S.turn
            1
            [ S.on S.precombatMain S.alice (S.castAction (S.aliasRef "curator") choices),
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice Move.Pass,
              S.on S.precombatMain S.alice (answering "ChooseAnyNumberIntoPile" "$piker"),
              S.on S.precombatMain S.bob (answering "ChoosePile" label)
            ]
        nameOf card = Set.singleton (CardName.MkCardName (Text.pack card))
        movedTo zone gs = do
          GameEvent.Moved m <- witnessedBy S.bob gs
          Monad.guard (ZoneChange.from (Moved.change m) == Zone.Library)
          Monad.guard (ZoneChange.to (Moved.change m) == zone)
          pure (ProjectedCharacteristics.names (Moved.characteristics m))
    faceUpTaken <- S.play s registry setup (taking "$piker") S.priorityGame
    Spec.assertEqWith s "bob saw the face-up pile reach alice's hand" (movedTo Zone.Hand faceUpTaken) [nameOf "Goblin Piker"]
    Spec.assertEqWith s "and the face-down one land in her graveyard" (movedTo Zone.Graveyard faceUpTaken) [nameOf "Hill Giant"]
    faceDownTaken <- S.play s registry setup (taking "$giant") S.priorityGame
    Spec.assertEqWith s "bob did not see the face-down pile reach alice's hand" (movedTo Zone.Hand faceDownTaken) []
    Spec.assertEqWith s "bob saw the face-up pile land in her graveyard" (movedTo Zone.Graveyard faceDownTaken) [nameOf "Goblin Piker"]
    Spec.assertBool s (not (List.isInfixOf "Hill Giant" (encodedFor S.bob faceDownTaken))) "the face-down card reaches no part of bob's view"
  Spec.it s "CR 400.2 / 401.2 the card Leashling's cost puts from hand on top of the library reaches no part of the opponent's view" $ do
    let mine =
          (S.battlefield S.alice [S.settled "leashling" "Leashling"])
            { Seat.hand = Seq.fromList [S.aliased "giant" (S.cardSetup "Hill Giant"), S.aliased "piker" (S.cardSetup "Goblin Piker")],
              Seat.library = Seq.singleton (S.aliased "bears" (S.cardSetup "Grizzly Bears"))
            }
        setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.precombatMain
        script =
          S.turn
            1
            [ S.on S.precombatMain S.alice (Move.Answer (Answer.MkAnswer (Text.pack "ChooseCardInHand") (Reply.Text (Text.pack "$piker")) False)),
              S.on S.precombatMain S.alice (S.activateAction (S.aliasRef "leashling") Choices.none)
            ]
    gs <- S.play s registry setup script S.priorityGame
    Spec.assertEqWith s "the Piker went on top of alice's library" (fmap (\oid -> Projection.namesOf oid gs) (take 1 (Game.zoneMembers Zone.Library S.alice gs))) [Set.singleton (CardName.MkCardName (Text.pack "Goblin Piker"))]
    Spec.assertBool s (List.isInfixOf "Leashling" (encodedFor S.bob gs)) "the control: bob's view names the card he saw"
    Spec.assertBool s (not (List.isInfixOf "Goblin Piker" (encodedFor S.bob gs))) "the Piker reaches no part of bob's view"
  Spec.it s "CR 305.1 / 701.8a a land played this turn and then destroyed is drawn leaving the battlefield like every other" $ do
    let lands = [("p1", "Plains"), ("p2", "Plains"), ("p3", "Plains"), ("p4", "Plains")]
        mine =
          (S.battlefield S.alice (fmap (uncurry S.settled) lands))
            { Seat.hand = Seq.fromList [S.aliased "played" (S.cardSetup "Plains"), S.aliased "geddon" (S.cardSetup "Armageddon")]
            }
        setup = S.board (mine :| [S.battlefield S.bob [S.settled "theirs" "Forest"]]) S.alice S.precombatMain
        -- CR 605.3a: the played Plains is left over, so the payment declines it.
        choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef . fst) lands <> [Nothing])}
        script =
          S.turn
            1
            [ S.on S.precombatMain S.alice (S.playLand (S.aliasRef "played")),
              S.on S.precombatMain S.alice (S.castAction (S.aliasRef "geddon") choices)
            ]
        died name owner = Text.pack (name <> " is put into " <> owner <> "'s graveyard from the battlefield.")
    gs <- S.play s registry setup script S.priorityGame
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let drawn = drawnFor pid gs
          seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
      Spec.assertEqWith s (seat <> "every Plains, the one played this turn too") (Foldable.length (filter (== died "Plains" "Player 1") drawn)) 5
      Spec.assertEqWith s (seat <> "bob's Forest") (Foldable.length (filter (== died "Forest" "Player 2") drawn)) 1
      Spec.assertEqWith s (seat <> "the land play, once") (filter (Text.isInfixOf (Text.pack "Plains moves")) drawn <> filter (== Text.pack "Player 1 plays Plains.") drawn) [Text.pack "Player 1 plays Plains."]
      Spec.assertBool s (Foldable.elem (Text.pack "Armageddon is put into Player 1's graveyard from the stack.") drawn) (seat <> "CR 608.2n the spell's own move, told by no other entry")
      Spec.assertEqWith s (seat <> "CR 601.2a the cast's move, told by the cast") (filter (Text.isInfixOf (Text.pack "to the stack")) drawn) []
  -- CR 800.4a: carol concedes with a card in each zone; her permanent's and
  -- graveyard card's departures are in the open, her hand's and library's not.
  Spec.it s "CR 400.2 a conceding player's hidden cards leave unseen" $ do
    let carols =
          (S.playerSetup S.carol)
            { Seat.battlefield = Seq.singleton (S.settled "bears" "Grizzly Bears"),
              Seat.graveyard = Seq.singleton (S.aliased "giant" (S.cardSetup "Hill Giant")),
              Seat.hand = Seq.singleton (S.aliased "axe" (S.cardSetup "Lava Axe")),
              Seat.library = Seq.singleton (S.aliased "forest" (S.cardSetup "Forest"))
            }
        setup = S.board (S.playerSetup S.alice :| [S.playerSetup S.bob, carols]) S.alice S.precombatMain
    built <- S.buildBoardOrFail s registry setup
    let labelled name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
    bears <- labelled "bears"
    giant <- labelled "giant"
    axe <- labelled "axe"
    forest <- labelled "forest"
    let gs = S.departs Departure.Type.Conceded S.carol (Staged.state built)
        leftIn events = Set.fromList (do GameEvent.LeftTheGame l <- events; pure (LeftTheGame.object l))
    Spec.assertEqWith s "the control: every one of carol's cards left the game" (leftIn (fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events (GameState.turn gs))))) (Set.fromList [bears, giant, axe, forest])
    Foldable.for_ [S.alice, S.bob] $ \pid ->
      Spec.assertEqWith s (Text.unpack (Wording.player Wording.unnamed pid) <> ": CR 400.2 only the public departures") (leftIn (witnessedBy pid gs)) (Set.fromList [bears, giant])
  Spec.it s "CR 121.1 / 401.2 a draw is witnessed by both seats as the act alone, never the card" $ do
    let mine = (S.playerSetup S.alice) {Seat.library = Seq.fromList [S.cardSetup "Lava Axe", S.cardSetup "Forest"]}
        theirs = (S.playerSetup S.bob) {Seat.library = Seq.fromList [S.cardSetup "Forest"]}
        -- CR 103.8a: turn 2, since the first turn's draw is skipped.
        setup = (S.board (mine :| [theirs]) S.alice (Phase.Beginning BeginningStep.DrawStep)) {Board.turn = 2}
    gs <- S.play s registry setup Seq.empty S.drawStep
    Spec.assertBool s (not (List.isInfixOf "Lava Axe" (encodedFor S.bob gs))) "CR 401.2 bob's view names no card alice drew"
    Spec.assertBool s (List.isInfixOf "Lava Axe" (encodedFor S.alice gs)) "the control: alice's own view names it, in her hand"
    Foldable.for_ [S.alice, S.bob] $ \pid -> do
      let seen = witnessedBy pid gs
          seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
      Spec.assertEqWith
        s
        (seat <> "CR 121.1 alice drew")
        ( do
            GameEvent.Drew d <- seen
            pure (Drew.player d)
        )
        [S.alice]
      Spec.assertEqWith
        s
        (seat <> "CR 401.2 the move from library to hand is no one's to witness")
        ( Foldable.length
            ( do
                GameEvent.Moved _ <- seen
                pure ()
            )
        )
        0
      Spec.assertBool s (Foldable.elem (Text.pack "Player 1 draws a card.") (drawnFor pid gs)) (seat <> "drawn")
  Spec.it s "CR 708.4 a spell cast face down is witnessed by both seats as a face-down spell" $ do
    let mine =
          (S.battlefield S.alice (fmap (uncurry S.settled) [("m1", "Mountain"), ("m2", "Mountain"), ("m3", "Mountain")]))
            { Seat.hand = Seq.singleton (S.aliased "tracker" (S.cardSetup "Ainok Tracker"))
            }
        setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) ["m1", "m2", "m3"])}
        script = S.turn 1 [S.on S.precombatMain S.alice (Move.Cast (Casting.MkCasting (S.aliasRef "tracker") choices (Just True) Nothing))]
    gs <- S.play s registry setup script S.priorityGame
    Foldable.for_ [S.alice, S.bob] $ \pid ->
      Spec.assertEqWith
        s
        (Text.unpack (Wording.player Wording.unnamed pid) <> ": CR 708.2a a nameless cast")
        ( do
            GameEvent.SpellCast c <- witnessedBy pid gs
            pure (ProjectedCharacteristics.names (SpellWasCast.characteristics c))
        )
        [Set.empty]
    Spec.assertBool s (not (List.isInfixOf "Ainok Tracker" (encodedFor S.bob gs))) "CR 708.5 no name in bob's encoded view"
    Spec.assertBool s (Foldable.elem (Text.pack "Player 1 casts a face-down card.") (drawnFor S.bob gs)) "drawn"
  Spec.it s "CR 709.5d a token copy of a Room is told as created with its doors locked, not as a face-down card" $ do
    let setup = S.board (S.battlefield S.alice [S.settled "p1" "Plains", S.settled "p2" "Plains", S.settled "yenna" "Yenna, Redtooth Regent", S.settled "room" "Roaring Furnace"] :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.manaSources = Seq.fromList (fmap (Just . S.aliasRef) ["p1", "p2"])}
        script = S.turn 1 [S.on S.precombatMain S.alice (S.activateAction (S.aliasRef "yenna") choices)]
    gs <- S.play s registry setup script S.priorityGame
    Foldable.for_ [S.alice, S.bob] $ \pid ->
      Spec.assertEqWith s (seatWords pid <> "the token") (filter (Text.isSuffixOf (Text.pack "is created.")) (drawnFor pid gs)) [Text.pack "Roaring Furnace // Steaming Sauna (locked) is created."]

-- Alice's face-down Ainok Tracker, read off the zone `zoneOf` lists from both
-- seats: the CR 708.2a values to each, the card to alice alone, no name of it
-- in bob's encoded view or drawing, and nothing in bob's view as it becomes
-- `other`.
faceDownViews :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Printing.Printing -> Printing.Printing -> GameState.GameState -> (PlayerView.Type.PlayerView -> [ObjectView.ObjectView]) -> m ()
faceDownViews s tracker other gs zoneOf = do
  let viewOf pid = zoneOf (PlayerView.viewFor (Viewpoint.Seat pid) gs)
      shown pid = fmap (\c -> (ProjectedCharacteristics.names c, ProjectedCharacteristics.power c, ProjectedCharacteristics.toughness c)) . ObjectView.characteristics <$> viewOf pid
      card pid = fmap (\c -> (ProjectedCharacteristics.names c, ProjectedCharacteristics.power c)) . ObjectView.face <$> viewOf pid
      nameless :: Maybe (Set.Set CardName.CardName, Maybe Integer, Maybe Integer)
      nameless = Just (Set.empty, Just 2, Just 2)
      name = S.printingName tracker
      rendered = Text.unpack (Common.render (Codec.encode Codec.PlayerView.codec (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)))
  Spec.assertEqWith s "CR 708.2 bob sees a nameless 2/2" (shown S.bob) [nameless]
  Spec.assertEqWith s "CR 708.5 alice looks at the card" (card S.alice) [Just (Set.singleton name, Just 3)]
  Spec.assertEqWith s "CR 708.5 bob may not" (card S.bob) [Nothing]
  Spec.assertEqWith s "CR 708.2 alice's permanent is the 2/2 all the same" (shown S.alice) [nameless]
  Spec.assertBool s (not (List.isInfixOf (Text.unpack (CardName.unwrap name)) rendered)) "no name in bob's encoded view"
  Spec.assertEqWith s "bob's drawing" (fmap (Wording.describe Wording.unnamed (PlayerView.viewFor (Viewpoint.Seat S.bob) gs)) (viewOf S.bob)) [Text.pack "a face-down card 2/2"]
  Spec.assertEqWith s "alice's drawing" (fmap (Wording.describe Wording.unnamed (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)) (viewOf S.alice)) [Text.pack "a face-down card (Ainok Tracker) 2/2"]
  Spec.assertEqWith s "CR 708.5 bob's view does not move as the card behind it changes" (snd (leaks other gs)) []

-- The state at each question of a seeded game between bots: four turns, so
-- hands, libraries and a battlefield, well past a hundred questions.
botGame :: NonEmpty (PlayerId.PlayerId, Deck.Deck) -> [GameState.GameState]
botGame matchup =
  let recording :: Observer.Observer (State.StateT Generator.Generator (State.State [GameState.GameState]))
      recording = Observer.MkObserver {Observer.before = \asked -> Trans.lift (State.modify' (Asked.game asked :)), Observer.after = \_ _ -> pure ()}
      seats :: Map.Map PlayerId.PlayerId (Answerer.Answerer (Asked.Asked GameState.GameState) (State.StateT Generator.Generator (State.State [GameState.GameState])))
      seats = Map.fromList [(S.alice, Driver.seated (Bot.bot []) Chance.chance), (S.bob, Driver.seated (Bot.bot []) Chance.chance)]
   in reverse (State.execState (State.evalStateT (S.playedThrough 4 [recording] (Driver.bySeat seats Chance.chance) matchup) (S.seeded 1)) [])

-- Each viewpoint, a seat's or the public one, whose view moves when every
-- object it may not see (CR 400.2) is given `other`'s card and other chosen
-- names, with how many objects changed across them.
leaks :: Printing.Printing -> GameState.GameState -> (Int, [Viewpoint.Viewpoint])
leaks other gs =
  let changed viewpoint = Foldable.length (filter (hiddenFrom viewpoint) (Map.keys (GameState.objects gs)))
      hiddenFrom viewpoint oid = Visibility.sees viewpoint oid gs /= Visibility.Type.Visible
      moved viewpoint = PlayerView.viewFor viewpoint (perturbed other viewpoint gs) /= PlayerView.viewFor viewpoint gs
      viewpoints = Viewpoint.Public : fmap Viewpoint.Seat (NonEmpty.toList S.bothPlayers)
   in (Foldable.sum (fmap changed viewpoints), filter moved viewpoints)

-- Every object `viewpoint` may not see, its card `other` and its chosen names
-- another.
perturbed :: Printing.Printing -> Viewpoint.Viewpoint -> GameState.GameState -> GameState.GameState
perturbed other viewpoint gs =
  let (printingId, interned) = Game.intern other gs
      renamed = CardName.MkCardName (Text.pack "Mindslaver")
      swap oid obj
        | Visibility.sees viewpoint oid gs == Visibility.Type.Visible = obj
        | otherwise =
            obj
              { Object.source = case Object.source obj of
                  Source.OfCard _ -> Source.OfCard printingId
                  source -> source,
                Object.chosen = (Object.chosen obj) {ObjectChoices.names = fmap (fmap (Set.map (const renamed))) (ObjectChoices.names (Object.chosen obj))}
              }
   in interned {GameState.objects = Map.mapWithKey swap (GameState.objects interned)}

-- The board once every reveal's window has closed (CR 701.20a).
settledReveals :: GameState.GameState -> GameState.GameState
settledReveals gs = gs {GameState.objects = fmap (\o -> o {Object.revealed = Set.empty}) (GameState.objects gs)}

-- A game after setup: alice red, bob green, hands drawn.
started :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
started s registry = do
  red <- Cards.redDeck (S.printingOf s registry)
  green <- Cards.greenDeck (S.printingOf s registry)
  let matchup = (S.alice, red) :| [(S.bob, green)]
  pure (snd (Engine.runGamePure S.castAnswer (Setup.gameWith GameSettings.plain (fmap fst matchup)) (Setup.newGame (Resolve.performHandAction Engine.runner) matchup)))

-- A player's hand and library.
hiddenOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
hiddenOf pid gs = Game.zoneMembers Zone.Hand pid gs <> Game.zoneMembers Zone.Library pid gs

-- The events a seat's view says it witnessed this turn.
witnessedBy :: PlayerId.PlayerId -> GameState.GameState -> [GameEvent.GameEvent]
witnessedBy pid = fmap LoggedEvent.event . PlayerView.Type.witnessed . PlayerView.viewFor (Viewpoint.Seat pid)

-- Wording.event's sentence for each of them.
drawnFor :: PlayerId.PlayerId -> GameState.GameState -> [Text.Text]
drawnFor pid gs =
  let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
   in Maybe.mapMaybe (Wording.event Wording.unnamed Nothing view) (PlayerView.Type.witnessed view)

-- Wording.events's sentences for the seat, as its log tells them.
loggedFor :: PlayerId.PlayerId -> GameState.GameState -> [Text.Text]
loggedFor pid gs =
  let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
   in Wording.events Wording.unnamed (Just pid) view (PlayerView.Type.witnessed view)

-- A seat's view as its client receives it.
encodedFor :: PlayerId.PlayerId -> GameState.GameState -> String
encodedFor pid gs = Text.unpack (Common.render (Codec.encode Codec.PlayerView.codec (PlayerView.viewFor (Viewpoint.Seat pid) gs)))

-- Foretells `oid` when offered (CR 702.143a), and otherwise passes.
foretelling :: ObjectId.ObjectId -> Prompt.Prompt r -> r
foretelling oid p = case p of
  Prompt.ChooseAction _ _ actions
    | Foldable.elem (Action.Type.Foretell oid) actions -> Action.Type.Foretell oid
    | otherwise -> Action.Type.Pass
  _ -> S.identityAnswer p

seatOf :: PlayerId.PlayerId -> PlayerView.Type.PlayerView -> Maybe SeatView.SeatView
seatOf pid = Foldable.find ((== pid) . SeatView.player) . PlayerView.Type.seats

-- Alice's cast of a modal spell off `n` of the named land, those modes chosen,
-- on the stack.
castModal :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> Int -> [Natural.Type.Natural] -> m GameState.GameState
castModal s registry name land n indices = do
  lands <- S.printingOf s registry land
  printing <- S.printingOf s registry name
  let (spell, staged) = S.addHandCard printing S.alice (S.landsFor lands S.alice n (Setup.emptyGame S.bothPlayers))
      choosing :: Prompt.Prompt r -> r
      choosing p = case p of
        Prompt.ChooseModes {} -> Seq.fromList (fmap ModeIndex.MkModeIndex indices)
        _ -> S.identityAnswer p
  pure (S.runPure choosing staged (S.cast S.alice spell))

-- Target only the offered recipients `wanted` accepts.
aimedAt :: (Recipient.Recipient -> Bool) -> Prompt.Prompt r -> r
aimedAt wanted p = case p of
  Prompt.ChooseTargets _ _ _ asked -> fmap (Set.filter wanted . snd) asked
  _ -> S.identityAnswer p

-- Each seat sees `dependent` carry `link` alone; its sheet words it as
-- `mine`, the other end's as `theirs`, and a look at the other end lights
-- `dependent` (Web.Card.linkedTo).
linkedBoth :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> ObjectId.ObjectId -> ObjectLink.ObjectLink -> String -> String -> m ()
linkedBoth s gs dependent link mine theirs =
  Foldable.for_ [S.alice, S.bob] $ \pid -> do
    let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
        seat = Text.unpack (Wording.player Wording.unnamed pid) <> ": "
        sheet oid = foldMap (Web.Card.status False Wording.unnamed Map.empty view) (Map.lookup oid (Wording.objects view))
        other = Web.Card.linkEnd link
    Spec.assertEqWith s (seat <> "the link") (linksOf pid gs dependent) [link]
    Spec.assertBool s (Foldable.elem (Text.pack mine) (sheet dependent)) (seat <> "its sheet: " <> show (sheet dependent))
    Spec.assertBool s (Foldable.elem (Text.pack theirs) (sheet other)) (seat <> "the other end's sheet: " <> show (sheet other))
    Spec.assertBool s (Set.member dependent (Web.Card.linkedTo view other)) (seat <> "a look at the other end lights it")

-- What `pid`'s view says affects `oid`, and its sheet's lines saying so.
affectedOf :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> [AffectedBy.AffectedBy]
affectedOf pid gs oid = foldMap (Foldable.toList . ObjectView.affectedBy) (Map.lookup oid (Wording.objects (PlayerView.viewFor (Viewpoint.Seat pid) gs)))

affectedLines :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> [Text.Text]
affectedLines pid gs oid =
  let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
   in filter (Text.isPrefixOf (Text.pack "Affected by")) (foldMap (Web.Card.status False Wording.unnamed Map.empty view) (Map.lookup oid (Wording.objects view)))

-- The lines on `oid`'s sheet for the delayed triggers waiting on it.
delayedLines :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> [Text.Text]
delayedLines pid gs oid =
  let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
   in filter (Text.isPrefixOf (Text.pack "Delayed trigger")) (foldMap (Web.Card.status False Wording.unnamed Map.empty view) (Map.lookup oid (Wording.objects view)))

-- The one permanent of this name.
permanentNamed :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> String -> m ObjectId.ObjectId
permanentNamed s gs name = case filter ((== Set.singleton (CardName.MkCardName (Text.pack name))) . (\oid -> Projection.namesOf oid gs)) (fmap ObjectView.object (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))) of
  [oid] -> pure oid
  oids -> Spec.assertFailure s (show (Foldable.length oids) <> " permanents are named " <> name)

-- Kicks what can be kicked, once.
kicking :: Prompt.Prompt r -> r
kicking p = case p of
  Prompt.ChooseKicker {} -> KickerDecision.Pays 1
  _ -> S.identityAnswer p

-- Alice's end step begun, with what triggers put on the stack (CR 603.3).
atEndStep :: GameState.GameState -> GameState.GameState
atEndStep gs = S.runPure S.identityAnswer (S.withEvents [GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) S.alice)] gs) Engine.settleForPriority

-- Alice's `spell` cast in her main phase aimed at `target`, and resolved.
resolvingAt :: ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
resolvingAt target gs spell = S.runPure (aimedAt ((== Just target) . Recipient.objectOf)) (primedMain gs) (S.cast S.alice spell >> Engine.priorityLoop)

-- Alice's spell of this name, paid for with two lands, aimed at one of bob's two
-- creatures of that name and resolved: the target, its twin, and the game.
sprayed :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> String -> m (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
sprayed s registry name landName creatureName = do
  land <- S.printingOf s registry landName
  creature <- S.printingOf s registry creatureName
  printing <- S.printingOf s registry name
  let (target, g1) = S.addPermanent creature S.bob (S.landsFor land S.alice 2 (Setup.emptyGame S.bothPlayers))
      (twin, g2) = S.addPermanent creature S.bob g1
      (spell, placed) = S.addHandCard printing S.alice g2
  pure (target, twin, resolvingAt target placed spell)

-- Alice's activation of the `n`th activated ability of the card named, aimed at
-- one of bob's two Goblin Pikers and resolved, with three lands named `land` and
-- a card in hand to pay for it: the card's permanent, the Piker, its twin, and
-- the game.
activatedAt :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> Int -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
activatedAt s registry name landName n = do
  land <- S.printingOf s registry landName
  piker <- S.printingOf s registry "Goblin Piker"
  printing <- S.printingOf s registry name
  card <- S.cardOf s registry name
  ability <- maybe (Spec.assertFailure s (name <> " lacks that ability")) pure (Maybe.listToMaybe (drop n (Foldable.concatMap Face.activatedAbilities (NonEmpty.toList (Card.faces card)))))
  let (source, g1) = S.addPermanent printing S.alice (S.landsFor land S.alice 3 (Setup.emptyGame S.bothPlayers))
      (target, g2) = S.addPermanent piker S.bob g1
      (twin, g3) = S.addPermanent piker S.bob g2
      placed = primedMain (snd (S.addHandCard land S.alice g3))
  pure (source, target, twin, S.runPure (aimedAt ((== Just target) . Recipient.objectOf)) placed (Activate.activateAbility S.alice source ability >> Engine.Stack.resolveTop))

-- The cleanup step's turn-based actions (CR 514.2).
cleanedUp :: GameState.GameState -> GameState.GameState
cleanedUp gs = S.runPure S.identityAnswer gs (Engine.runTurnBasedActions (Phase.Ending EndingStep.Cleanup))

-- The links `pid`'s view shows on `oid`.
linksOf :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> [ObjectLink.ObjectLink]
linksOf pid gs oid = foldMap (Foldable.toList . ObjectView.links) (Map.lookup oid (Wording.objects (PlayerView.viewFor (Viewpoint.Seat pid) gs)))

-- The event `pid`'s view says `oid` waits for.
awaitingOf :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> Maybe AwaitedEvent.AwaitedEvent
awaitingOf pid gs oid = Map.lookup oid (Wording.objects (PlayerView.viewFor (Viewpoint.Seat pid) gs)) >>= ObjectView.awaiting

-- Every sheet line in `pid`'s view saying what brings an object back.
comebacks :: PlayerId.PlayerId -> GameState.GameState -> [Text.Text]
comebacks pid gs =
  let view = PlayerView.viewFor (Viewpoint.Seat pid) gs
      isComeback line = Foldable.any (\start -> Text.isPrefixOf (Text.pack start) line) ["Returns when", "Phases in when"]
   in filter isComeback (foldMap (Web.Card.status False Wording.unnamed Map.empty view) (Map.elems (Wording.objects view)))

-- The permanents of that name, none phased out.
permanentsNamed :: String -> GameState.GameState -> [ObjectId.ObjectId]
permanentsNamed name gs = filter (\oid -> Set.member (CardName.MkCardName (Text.pack name)) (Projection.namesOf oid gs)) (Set.toList (GameState.battlefield gs))

-- A seat, as a failing assertion names it.
seatWords :: PlayerId.PlayerId -> String
seatWords pid = Text.unpack (Wording.player Wording.unnamed pid) <> ": "

-- `oid` destroyed, nothing after it resolved.
destroying :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
destroying oid gs = S.runPure S.identityAnswer gs (Event.destroy Settle.none Regenerability.Regenerable [oid])

primedMain :: GameState.GameState -> GameState.GameState
primedMain =
  Game.overTurn
    ( \registers ->
        registers
          { TurnRegisters.activePlayer = S.alice,
            TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.priority = Just S.alice
          }
    )
