{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- Runs a scenario: places its board, answers the engine's prompts from its
-- timeline, and evaluates its checks. The one boundary through which something
-- other than the rules core says what happens in a game, as #146 set out, and
-- the test suite's gameplay harness.
module Parun.Scenario where

import qualified Control.Exception as Exception
import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import Data.Sequence (ViewL ((:<)), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Check as Codec.Check
import qualified Parun.Codec.Choices as Codec.Choices
import qualified Parun.Codec.Daytime as Codec.Daytime
import qualified Parun.Codec.Designation as Codec.Designation
import qualified Parun.Codec.Mana as Codec.Mana
import qualified Parun.Codec.Move as Codec.Move
import qualified Parun.Codec.Phase as Codec.Phase
import qualified Parun.Codec.PlayerDesignation as Codec.PlayerDesignation
import qualified Parun.Codec.Reference as Codec.Reference
import qualified Parun.Codec.Reply as Codec.Reply
import qualified Parun.Codec.Timed as Codec.Timed
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Action as ActionEngine
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Engine.Card
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Contraption as Contraption
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Driver as Driver
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Damage as Event.Damage
import qualified Parun.Engine.Event.Trigger as Event.Trigger
import qualified Parun.Engine.Filter as Engine.Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Ledger as Ledger
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Resolve.Common as Resolve.Common
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Script as Script
import qualified Parun.Engine.Seating as Seating
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Sticker as Sticker
import qualified Parun.Engine.StickerSupply as StickerSupply
import qualified Parun.Engine.Subtype as Engine.Subtype
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.TextWord as Engine.TextWord
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Interpreter as Interpreter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Registry as Registry
import qualified Parun.Scenario.Offer as Offer
import qualified Parun.Scenario.Prompt as Prompt
import qualified Parun.Scenario.PromptOffer as PromptOffer
import qualified Parun.Scenario.Reply as Reply
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Activation as Activation
import qualified Parun.Types.Announced as Announced
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.Answer as Answer
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackersAre as AttackersAre
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.BlockersAre as BlockersAre
import qualified Parun.Types.Board as Board
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Casting as Casting
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.Check as Check
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostOffer as CostOffer
import qualified Parun.Types.CountIs as CountIs
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.CountersAre as CountersAre
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageIs as DamageIs
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DefendersAre as DefendersAre
import qualified Parun.Types.Discrepancy as Discrepancy
import qualified Parun.Types.Emperors as Emperors
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.Entrant as Entrant
import qualified Parun.Types.Entry as Entry
import qualified Parun.Types.Existence as Existence
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GuessAnswer as GuessAnswer
import qualified Parun.Types.KeywordsAre as KeywordsAre
import qualified Parun.Types.Label as Label
import qualified Parun.Types.LifeIs as LifeIs
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ManaValueIs as ManaValueIs
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Move as Move
import qualified Parun.Types.NamesAre as NamesAre
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.OwnershipChange as OwnershipChange
import qualified Parun.Types.Paying as Paying
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlacedSticker as PlacedSticker
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCountersAre as PlayerCountersAre
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PowerToughnessIs as PowerToughnessIs
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt.Type
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Readiness as Readiness
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reference as Reference
import qualified Parun.Types.Reply as ReplyType
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Scenario as Scenario
import qualified Parun.Types.ScenarioFailure as Failure
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackPlacement as StackPlacement
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.Start as Start
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.Stop as Stop
import qualified Parun.Types.SubtypesAre as SubtypesAre
import qualified Parun.Types.Taking as Taking
import qualified Parun.Types.TappedIs as TappedIs
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypesAre as TypesAre
import qualified Parun.Types.View as View
import qualified Parun.Types.ViewIs as ViewIs
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.When as When
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | What a run carries between prompts: the entries not yet taken, keyed by
-- their moment, the board's labels, and the cast or activation whose own
-- prompts are still being answered, and a move answered to be refused, with
-- the kind of prompt it answered, and a refused action taken at priority with
-- the state it was taken on.
data Rehearsal = MkRehearsal
  { queues :: Map.Map When.When (Seq.Seq Timed.Timed),
    staged :: Staged.Staged,
    pending :: Maybe (When.When, Move.Move, Choices.Choices),
    refusing :: Maybe (When.When, Move.Move, Text.Text),
    reversing :: Maybe (When.When, Move.Move, PlayerId.PlayerId, GameState.GameState),
    -- | A move taken at priority and the state it was taken on, until the next
    -- priority prompt shows the engine made it. The engine's priority loop asks
    -- again after reversing one; a run ending first had no engine acting on it.
    -- Kept per depth (When.depth), so a subgame's prompts (CR 730.1a) leave the
    -- game they interrupt waiting for its own.
    awaiting :: Map.Map Natural.Type.Natural (When.When, Move.Move, GameState.GameState),
    -- | The state the last priority prompt was asked in, which the next one's
    -- log must account for (Parun.Engine.Ledger), per depth like `awaiting`.
    audited :: Map.Map Natural.Type.Natural GameState.GameState,
    -- | How many games enclose the one asking the current prompt (CR 730.1a),
    -- which every key the run builds carries.
    depth :: Natural.Type.Natural,
    -- | CR 108.1: the Oracle card reference, as far as the run has asked it:
    -- each name's card, and the face it answers to when chosen
    -- (Interpreter.chosenFace), a name it lacks mapped to neither; Nothing for
    -- a run holding none, whose every lookup answers neither.
    reference :: Maybe (Map.Map CardName.CardName (Maybe Card.Card, Maybe (Face.Face Card.Card))),
    -- | CR 108.1: every card of the reference, read to each depth a
    -- ReferenceCards or ReferenceNames prompt has asked for; read only beside
    -- a `reference`.
    catalogue :: Map.Map Depth [Card.Card],
    -- | Whether the run replays a game from its decks, which ends at the
    -- game's result or where its recording stops.
    replaying :: Bool,
    -- | Where a replayed recording stopped: the state the first prompt past
    -- its last entry was asked in.
    ended :: Maybe GameState.GameState,
    -- | Each prompt other than priority asked so far, oldest first, by depth,
    -- turn, decider and kind: what the Asked view reads.
    promptsAsked :: Seq.Seq (Natural.Type.Natural, Natural.Type.Natural, Maybe Label.Label, Text.Text),
    -- | How many entries the run has taken.
    entriesTaken :: Natural.Type.Natural,
    -- | How many a replay takes before it stops (`replay`); Nothing to run on.
    stopAt :: Maybe Natural.Type.Natural,
    -- | Where the run stands if it stops before the next entry: in the
    -- question being answered.
    stopHere :: Maybe (Natural.Type.Natural -> Timed.Timed -> Stop.Stop),
    -- | How many whole steps the run has driven (Driver.drive), and the
    -- start of each it kept for a later replay (`replay`).
    stepsDriven :: Natural.Type.Natural,
    stepsKept :: Steps
  }

type Run = State.StateT Rehearsal Progress

-- | Why a run stopped short: a failure, or a name its reference has yet to be
-- asked, or its whole reference to a depth, which `run` fetches before running
-- again from the start.
data Halt
  = Failed Failure.ScenarioFailure
  | Fetching CardName.CardName
  | Enumerating Depth

-- | How far each card of an enumerated reference is read: whole
-- (Registry.cards), or as far as its characteristics
-- (Registry.characteristics).
data Depth
  = Whole
  | Characteristics
  deriving (Eq, Ord)

-- | Where a run stands: done, halted, or paused at a replay's stop (popAt)
-- with the run's state there and the rest of the run, which goes on from
-- that state as a run not stopping there does.
data Progress a
  = MkDone a
  | MkHalted Halt
  | MkPaused Stop.Stop Rehearsal (Rehearsal -> Progress a)

instance Functor Progress where
  fmap = Monad.liftM

instance Applicative Progress where
  pure = MkDone
  (<*>) = Monad.ap

instance Monad Progress where
  progress >>= next = case progress of
    MkDone a -> next a
    MkHalted stopped -> MkHalted stopped
    MkPaused stop rehearsal rest -> MkPaused stop rehearsal (rest >=> next)

-- | Halts the run.
halt :: Halt -> Run a
halt = Trans.lift . MkHalted

-- | A run's progress up to its first pause, which halts it there.
settled :: Progress a -> Either (Either Halt (Stop.Stop, Rehearsal)) a
settled progress = case progress of
  MkDone a -> Right a
  MkHalted stopped -> Left (Left stopped)
  MkPaused stop rehearsal _ -> Left (Right (stop, rehearsal))

-- | The run, with `handler` taking over a halt it reaches, past any pause.
catchHalt :: Progress a -> (Halt -> Progress a) -> Progress a
catchHalt progress handler = case progress of
  MkHalted stopped -> handler stopped
  MkPaused stop rehearsal rest -> MkPaused stop rehearsal (\resumed -> catchHalt (rest resumed) handler)
  MkDone a -> MkDone a

-- | Build, run from the board's step, check. The entry point for a scenario
-- written as data: whole steps (CR 500.1) until the timeline is spent, the game
-- is over, or the turn passes the last one the timeline names. A game from
-- decks is set up first (CR 103) and runs to its result or to where its
-- recording stops. Its final checks then run on that state.
--
-- The run is pure, so the engine's card lookups (CR 108.1) are answered from
-- the cards fetched so far. A lookup of any other name halts the run, which
-- fetches that name and runs again from the start: a run looks up the names
-- the engine asks and nothing else a scenario says. A lookup reaching a card
-- file the registry cannot use fails the run with MkInvalidCorpus.
-- Parun.ScenarioSpec's "a run looks up only the cards its scenario names"
-- proves both. A ReferenceCards prompt halts it likewise, once, for the whole
-- reference (Registry.cards), which every later run reads.
run :: (Monad m) => Registry.Registry m -> Scenario.Scenario -> m (Either Failure.ScenarioFailure GameState.GameState)
run registry = fmap (fmap Stop.state . snd) . replay registry unkept Nothing

-- | What replays of one scenario keep for the next: the part of the Oracle
-- card reference fetched (CR 108.1), each name's card and the face it
-- answers to when chosen, and every card once asked for them all; and,
-- where kept, the start of each whole step a run reached (Driver.drive) by
-- how many entries it had taken, the latest of each count, with the state
-- the run stood in there; the runs paused at the last few stops, by
-- entries taken, the most recently paused or reached first (pausesKept);
-- and a run paused in each span of `markEvery` entries any run passed, by
-- entries taken (#10657).
data Kept = MkKept
  { keptNames :: Map.Map CardName.CardName (Maybe Card.Card, Maybe (Face.Face Card.Card)),
    keptWhole :: Map.Map Depth [Card.Card],
    keepingSteps :: Bool,
    keptSteps :: Steps,
    keptPauses :: [(Natural.Type.Natural, Paused)],
    keptMarks :: Map.Map Natural.Type.Natural Paused
  }

-- | A replay paused at its stop: the stop, the run's state there, and the
-- rest of the run (Progress).
data Paused = MkPausedAt Stop.Stop Rehearsal (Rehearsal -> Progress (Steps, Stop.Stop))

-- | How many paused runs a replay keeps: one for the position shown, one
-- for the run going on ahead of it, and a couple for positions gone back to.
pausesKept :: Int
pausesKept = 4

-- | How many entries apart a replay keeps a paused run (keptMarks), so a
-- jump within a long step replays at most this many entries from the
-- nearest one, not the whole step from its start.
markEvery :: Natural.Type.Natural
markEvery = 16

-- | The marks with the run paused after `taken` entries, unless one is
-- kept in its span of markEvery entries already.
marked :: Natural.Type.Natural -> Paused -> Map.Map Natural.Type.Natural Paused -> Map.Map Natural.Type.Natural Paused
marked taken paused marks =
  let from = taken - mod taken markEvery
   in case Map.lookupGE from marks of
        Just (k, _) | k < from + markEvery -> marks
        _ -> Map.insert taken paused marks

-- | The start of each whole step a run reached, by entries taken: the
-- step's state and the run's.
type Steps = Map.Map Natural.Type.Natural (GameState.GameState, Rehearsal)

-- | Each seat's label, in seating order.
seatsOf :: Scenario.Scenario -> [Label.Label]
seatsOf scenario = case Scenario.start scenario of
  Start.FromBoard board -> fmap Seat.name (NonEmpty.toList (Board.seats board))
  Start.FromDecks _ entrants _ _ -> fmap Entrant.name (NonEmpty.toList entrants)

-- | Nothing kept, and nothing to keep: a single run.
unkept :: Kept
unkept = MkKept Map.empty Map.empty False Map.empty [] Map.empty

-- | Nothing kept yet, each step to be: the web client's replay.
keeping :: Kept
keeping = unkept {keepingSteps = True}

-- | `run`, stopped once it has taken that many entries, before it takes
-- another, or at the end when it is Nothing or more than it takes: the web
-- client's replay (Parun.Browser.Replay), which reaches a position the way
-- the test runner does. A failure on the way fails the replay.
--
-- It starts from what earlier replays `kept`, and gives back what it holds
-- after (#9655): the run resumes at the latest step start kept that had
-- taken no more entries than the stop asks, else at the start, and the
-- reference fetched answers the lookups as fetching it again would. The
-- run from a step start is the one that reached it, since between whole
-- steps the game is its state and the run its Rehearsal, the budget
-- counted on from the steps run before. Parun.RecordSpec's "a replay
-- resumed from the steps kept stops where a fresh one does" proves it.
--
-- A run paused at a kept stop no further than this one, and no earlier than
-- the step start it would resume at, goes on instead to the first pause at
-- this stop or past it (#9818): a pause stops nothing, so the rest of the
-- run is the one a later stop's run takes, and a run stopped at a position
-- stops at the first entry it takes there. A halt on the way leaves it to
-- the run from the step start. Parun.RecordSpec's "a replay going on from a
-- kept pause stops where a fresh one does" proves it. So does one paused
-- on the way to an earlier stop (keptMarks): a run kept pauses at every
-- markEvery entries it passes, which a later stop goes on from (#10657);
-- Parun.RecordSpec's "a replay going back within a step goes on from a mark"
-- proves it.
replay :: (Monad m) => Registry.Registry m -> Kept -> Maybe Natural.Type.Natural -> Scenario.Scenario -> m (Kept, Either Failure.ScenarioFailure Stop.Stop)
replay registry kept stop scenario = maybe (fresh registry kept stop scenario) pure (stop >>= goOn kept)

-- | The replay to the stop `at` going on from the latest run `kept` paused
-- there or before, unless it paused before the step start a fresh replay
-- resumes at, or halts on the way.
goOn :: Kept -> Natural.Type.Natural -> Maybe (Kept, Either Failure.ScenarioFailure Stop.Stop)
goOn kept at = do
  let start = maybe 0 fst (Map.lookupLE at (keptSteps kept))
      candidates = fmap (\(from, paused) -> (from, paused)) (filter (\(from, _) -> (from <= at) && (from >= start)) (keptPauses kept <> Maybe.maybeToList (Map.lookupLE at (keptMarks kept))))
  (from, MkPausedAt reached here rest) <- Maybe.listToMaybe (List.sortOn (Ord.Down . fst) candidates)
  let others = filter ((/= from) . fst) (keptPauses kept)
      remember taken paused = take pausesKept ((taken, paused) : others)
      walk marks progress = case progress of
        MkPaused next there later ->
          let paused = MkPausedAt next there later
           in if entriesTaken there >= at
                then Just (kept {keptSteps = stepsKept there, keptPauses = remember (entriesTaken there) paused, keptMarks = marked (entriesTaken there) paused marks}, Right next)
                else walk (marked (entriesTaken there) paused marks) (later there)
        MkDone (finalSteps, final) -> Just (kept {keptSteps = finalSteps, keptPauses = others, keptMarks = marks}, Right final)
        MkHalted _ -> Nothing
  if from == at
    then Just (kept {keptPauses = remember from (MkPausedAt reached here rest)}, Right reached)
    else walk (keptMarks kept) (rest here {reference = Just (keptNames kept), catalogue = keptWhole kept, stepsKept = keptSteps kept})

-- | `replay` from the latest step start kept, else from the start. A kept
-- run pauses on the way at the first multiple of markEvery entries and at
-- each entry after, and marks them (keptMarks).
fresh :: (Monad m) => Registry.Registry m -> Kept -> Maybe Natural.Type.Natural -> Scenario.Scenario -> m (Kept, Either Failure.ScenarioFailure Stop.Stop)
fresh registry kept stop scenario =
  let dealt matchup gs = snd <$> Engine.runGameAsked answerPrompt gs (Setup.newGame (Resolve.performHandAction Engine.playSubgame) matchup)
   in do
        staging <- case Scenario.start scenario of
          Start.FromBoard board -> fmap (fmap (\placed' -> (placed', pure (Staged.state placed')))) (stage registry board)
          Start.FromDecks settings entrants starter picked -> fmap (fmap (\(seated, matchup) -> (seated, dealt matchup (Staged.state seated)))) (enter registry settings entrants starter picked)
        let fromDecks = case Scenario.start scenario of
              Start.FromBoard _ -> False
              Start.FromDecks {} -> True
            steps = keptSteps kept
            budget = case Scenario.start scenario of
              Start.FromBoard _ -> stepBudget
              Start.FromDecks {} -> replayBudget
            resumed = maybe (Map.lookupMax steps) (\x -> Map.lookupLE x steps) stop
            -- The first multiple of markEvery at or after the step start resumed at.
            boundary = let from = maybe 0 fst resumed in from + mod (markEvery - mod from markEvery) markEvery
            pausing = if keepingSteps kept then fmap (min boundary) stop else stop
            keepStep gs = State.modify' $ \rehearsal -> rehearsal {stepsKept = if keepingSteps kept then Map.insert (entriesTaken rehearsal) (gs, rehearsal {stepsKept = Map.empty}) (stepsKept rehearsal) else stepsKept rehearsal, stepsDriven = stepsDriven rehearsal + 1}
            onward driven = Driver.drive [] scripted (budget - driven) (\gs -> keepStep gs >> finished gs)
            attempt whole known = do
              (begin, playing) <- case resumed of
                Just (_, (gs, rehearsal)) -> pure (rehearsal, onward (stepsDriven rehearsal) gs)
                Nothing -> do
                  (board, opening) <- either (MkHalted . Failed) pure staging
                  pure ((rehearsalOf (Scenario.timeline scenario) board) {replaying = fromDecks}, opening >>= onward 0)
              (reached, rehearsal) <- State.runStateT playing begin {reference = Just known, catalogue = whole, stopAt = pausing, stepsKept = steps}
              let final = Maybe.fromMaybe reached (ended rehearsal)
              either (MkHalted . Failed) pure (settle rehearsal final)
              State.evalStateT (Foldable.traverse_ (expect Nothing final Nothing) (Scenario.final scenario)) rehearsal {depth = 0}
              pure (stepsKept rehearsal, Stop.MkEnded final)
            fetching whole known = walking whole known (keptMarks kept) (attempt whole known)
            -- The run on to its stop past the marks it pauses at first.
            walking whole known marks progress =
              let held taken = MkKept known whole (keepingSteps kept) taken (keptPauses kept) marks
               in case progress of
                    MkHalted (Fetching name) -> fetchInto registry name known >>= either (pure . (,) (held steps) . Left) (fetching whole)
                    MkHalted (Enumerating deep) -> enumerated deep registry >>= either (pure . (,) (held steps) . Left) (\every -> fetching (Map.insert deep every whole) known)
                    MkHalted (Failed failure) -> pure (held steps, Left failure)
                    MkPaused reached here rest
                      | maybe False (entriesTaken here <) stop -> walking whole known (marked (entriesTaken here) (MkPausedAt reached here rest) marks) (rest here)
                      | otherwise ->
                          let paused = if keepingSteps kept then take pausesKept ((entriesTaken here, MkPausedAt reached here rest) : filter ((/= entriesTaken here) . fst) (keptPauses kept)) else []
                              marks' = if keepingSteps kept then marked (entriesTaken here) (MkPausedAt reached here rest) marks else marks
                           in pure ((held (stepsKept here)) {keptPauses = paused, keptMarks = marks'}, Right reached)
                    MkDone (finalSteps, final) -> pure (held finalSteps, Right final)
        fetching (keptWhole kept) (keptNames kept)

-- | The reference `known` with a name's card and the face it answers to when
-- chosen (Interpreter.chosenFace) fetched into it.
fetchInto :: (Monad m) => Registry.Registry m -> CardName.CardName -> Map.Map CardName.CardName (Maybe Card.Card, Maybe (Face.Face Card.Card)) -> m (Either Failure.ScenarioFailure (Map.Map CardName.CardName (Maybe Card.Card, Maybe (Face.Face Card.Card))))
fetchInto registry name known = do
  card <- Registry.fetchCard registry name
  face <- Interpreter.chosenFace registry name
  pure (either (Left . Failure.MkInvalidCorpus) (\entry -> Right (Map.insert name entry known)) ((,) <$> card <*> face))

-- | Where a branch stands: answering from the timeline, or played on.
data Branching
  = MkScripted Rehearsal
  | MkOnward

-- | The scenario run as `replay` runs it to the stop at `at`, then played on
-- from that stop, every later question put to `onward`, until the game has a
-- result, `halting` holds between two whole steps played on, or a whole game's
-- steps (replayBudget) have passed: the web client's
-- branch (Parun.Browser.Replay.branch). The stop past the last entry is where
-- `replay` ends: a board's run at the end of the step its timeline is spent
-- in, a recording's at the first question past it. A name looked up is
-- fetched and the question asked again, where `run` starts over, which takes
-- the same answers to the same question.
branch :: (Monad m) => Registry.Registry m -> Natural.Type.Natural -> (GameState.GameState -> Bool) -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> Scenario.Scenario -> m (Either Failure.ScenarioFailure GameState.GameState)
branch registry at halting onward scenario =
  let -- A board's run hands over where `replay` ends it, and may halt from the next step on.
      stopping gs = do
        standing <- State.get
        case standing of
          MkScripted rehearsal | Right True <- settled (State.evalStateT (finished gs) rehearsal) -> False <$ State.put MkOnward
          MkScripted _ -> pure False
          MkOnward -> pure (halting gs)
   in do
        staging <- case Scenario.start scenario of
          Start.FromBoard board -> fmap (fmap (\placed' -> (placed', Nothing))) (stage registry board)
          Start.FromDecks settings entrants starter picked -> fmap (fmap (fmap Just)) (enter registry settings entrants starter picked)
        case staging of
          Left failure -> pure (Left failure)
          Right (board, matchup) ->
            let first = (rehearsalOf (Scenario.timeline scenario) board) {reference = Just Map.empty, replaying = Maybe.isJust matchup, stopAt = Just at}
                dealt = maybe (pure (Staged.state board)) (fmap snd . Engine.runGameAsked (answerBranch registry onward) (Staged.state board) . Setup.newGame (Resolve.performHandAction Engine.playSubgame)) matchup
             in Except.runExceptT (State.evalStateT (dealt >>= Driver.drive [] (Answerer.MkAnswerer (answerBranch registry onward)) replayBudget stopping) (MkScripted first))

-- | A branch's question: answered from the timeline until the stop, then by
-- `onward`.
answerBranch :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> Asked.Asked GameState.GameState r -> State.StateT Branching (Except.ExceptT Failure.ScenarioFailure m) r
answerBranch registry onward asked =
  let again = answerBranch registry onward asked
   in do
        standing <- State.get
        case standing of
          MkOnward -> Trans.lift (Trans.lift (Answerer.unwrap onward asked))
          MkScripted rehearsal
            | replaying rehearsal && Map.null (queues rehearsal) && recorded (Asked.prompt asked) -> State.put MkOnward >> again
            | otherwise -> case settled (State.runStateT (answerPrompt asked) rehearsal) of
                Right (answered, next) -> answered <$ State.put (MkScripted next)
                Left (Right _) -> State.put MkOnward >> again
                Left (Left (Failed failure)) -> Trans.lift (Except.throwE failure)
                Left (Left (Fetching name)) ->
                  Trans.lift (Trans.lift (fetchInto registry name (Maybe.fromMaybe Map.empty (reference rehearsal))))
                    >>= either (Trans.lift . Except.throwE) (\known -> State.put (MkScripted rehearsal {reference = Just known}) >> again)
                Left (Left (Enumerating deep)) ->
                  Trans.lift (Trans.lift (enumerated deep registry))
                    >>= either (Trans.lift . Except.throwE) (\every -> State.put (MkScripted rehearsal {catalogue = Map.insert deep every (catalogue rehearsal)}) >> again)

-- | CR 103: each entrant seated in seating order, numbered by its place, its
-- deck list read and its graveyard order set (CR 404.3), under `settings`'
-- options and format (CR 800.2, 100.2), nothing yet created, the matchup in
-- turn order from the starting player `starter` names, else the first (CR
-- 103.1), its log opening on the player `picked` names as picked at random to
-- choose it, if one was (Driver.pickedToChoose); Setup.newGame builds the
-- libraries.
enter :: (Monad m) => Registry.Registry m -> GameSettings.GameSettings -> NonEmpty.NonEmpty Entrant.Entrant -> Maybe Label.Label -> Maybe Label.Label -> m (Either Failure.ScenarioFailure (Staged.Staged, NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck)))
enter registry settings entrants starter picked = do
  let seated = NonEmpty.zip entrants (fmap PlayerId.MkPlayerId (0 :| [1 ..]))
      ids = Map.fromList (fmap (Bifunctor.first Entrant.name) (NonEmpty.toList seated))
  decks <- traverse (\(entrant, pid) -> fmap (either (Left . Failure.MkInvalidCorpus) (Bifunctor.bimap (Failure.MkUnreadableDeck (Entrant.name entrant) . Text.intercalate (Text.pack "; ") . fmap (DeckList.explain (const Nothing))) ((,) pid) . DeckList.sound)) (DeckList.parse registry (Text.unlines (Entrant.deck entrant)))) seated
  pure $ case Foldable.find ((> 1) . Foldable.length) (List.group (List.sort (fmap Entrant.name (NonEmpty.toList entrants)))) of
    Just (label : _) -> Left (Failure.MkDuplicateLabel label)
    _ -> do
      -- The starting player is the first turn's active player.
      first <- maybe (Right (PlayerId.MkPlayerId 0)) (\label -> maybe (Left (Failure.MkUnknownActivePlayer label)) Right (Map.lookup label ids)) starter
      chooser <- traverse (\label -> maybe (Left (Failure.MkNotAPlayer label)) Right (Map.lookup label ids)) picked
      matchup <- sequenceA decks
      let (before, from) = NonEmpty.break ((== first) . fst) matchup
          turnOrder = Maybe.fromMaybe matchup (NonEmpty.nonEmpty (from <> before))
          base = Setup.gameWith settings (fmap fst turnOrder)
          ordered = Driver.pickedToChoose chooser (Foldable.foldr (\(entrant, pid) -> Game.setGraveyardOrder pid (Entrant.graveyardOrder entrant)) base seated)
      pure (Staged.MkStaged ordered ids Map.empty, turnOrder)

-- | How many steps a replayed game may run: a whole game's worth.
replayBudget :: Natural.Type.Natural
replayBudget = 100000

-- | How many steps a data scenario may run: a bound, so a scenario whose moment
-- never comes fails rather than hangs.
stepBudget :: Natural.Type.Natural
stepBudget = 1000

-- | Whether the timeline is spent, or the game has passed the last turn it
-- names. A subgame's turns are its own (CR 730.1a), so only the main game's
-- count.
finished :: GameState.GameState -> Run Bool
finished gs = do
  rehearsal <- State.get
  let remaining = queues rehearsal
      lastTurn = maybe 0 (When.turn . fst) (Map.lookupMax (Map.filterWithKey (\key _ -> When.depth key == 0) remaining))
  pure $
    if replaying rehearsal
      then Maybe.isJust (ended rehearsal)
      else Map.null remaining || TurnRegisters.turnNumber (GameState.turn gs) > lastTurn

-- | Run one explicit engine entry point under a timeline, for a Haskell caller
-- whose subject is a subsystem rather than a whole game. An entry whose moment
-- never arrives is a failure, not a silently skipped claim.
rehearse :: Seq.Seq Timed.Timed -> Staged.Staged -> Game.Type.Game a -> Either Failure.ScenarioFailure (a, GameState.GameState)
rehearse timeline board game = do
  let halted stopped = case stopped of
        Left (Failed failure) -> failure
        -- Unreached: rehearsalOf holds no reference, which never fetches.
        Left (Fetching name) -> Failure.MkUnknownCard name
        Left (Enumerating _) -> Failure.MkUnknownCard (CardName.MkCardName (Text.pack "the card reference"))
        -- Unreached: rehearsalOf sets no stop.
        Right _ -> Failure.MkUnknownCard (CardName.MkCardName (Text.pack "a replay's stop"))
  ((value, final), rehearsal) <- Bifunctor.first halted (settled (State.runStateT (Engine.runGameAsked answerPrompt (Staged.state board) game) (rehearsalOf timeline board)))
  settle rehearsal final
  pure (value, final)

rehearsalOf :: Seq.Seq Timed.Timed -> Staged.Staged -> Rehearsal
rehearsalOf timeline board =
  let add queue timed = Map.insertWith (flip (<>)) (Timed.when timed) (Seq.singleton timed) queue
   in MkRehearsal
        { queues = Foldable.foldl' add Map.empty timeline,
          staged = board,
          pending = Nothing,
          refusing = Nothing,
          reversing = Nothing,
          awaiting = Map.empty,
          audited = Map.empty,
          depth = 0,
          reference = Nothing,
          catalogue = Map.empty,
          replaying = False,
          ended = Nothing,
          promptsAsked = Seq.empty,
          entriesTaken = 0,
          stopAt = Nothing,
          stopHere = Nothing,
          stepsDriven = 0,
          stepsKept = Map.empty
        }

-- | What a finished run still owes: choices its last action never used, and
-- entries whose moment never came, told apart by whether any is a move.
settle :: Rehearsal -> GameState.GameState -> Either Failure.ScenarioFailure ()
settle rehearsal final = case (pending rehearsal, refusing rehearsal) of
  _
    | Just (key, verb, actor, before) <- reversing rehearsal,
      not (reversed actor before final) ->
        Left (Failure.MkUnrefusedMove key verb Nothing)
  (Just (key, verb, choices), _)
    | choices /= Choices.none && Maybe.isNothing (reversing rehearsal) -> Left (Failure.MkUnusedActionChoices key verb choices)
  (_, Just (key, verb, _)) -> Left (Failure.MkUnrefusedMove key verb Nothing)
  _ ->
    let remaining = foldMap snd (Map.toAscList (queues rehearsal))
        turn = TurnRegisters.turnNumber (GameState.turn final)
        step = TurnRegisters.phase (GameState.turn final)
     in if Seq.null remaining
          then Right ()
          else
            if Foldable.any isMove remaining
              then Left (Failure.MkUnreachedEntries turn step remaining)
              else Left (Failure.MkUnrunChecks turn step remaining)

-- Board ----------------------------------------------------------------------

-- | Place a board directly, without zone-change events or settlement, so
-- nothing it places fires anything. The validity it guarantees is
-- REPRESENTATIONAL only: labels are unique, seats and controllers exist, and
-- every object sits in exactly the zone its Object records.
stage :: (Monad m) => Registry.Registry m -> Board.Board -> m (Either Failure.ScenarioFailure Staged.Staged)
stage registry board =
  let seated = NonEmpty.zip (Board.seats board) (fmap PlayerId.MkPlayerId (0 :| [1 ..]))
      ids = Map.fromList (fmap (Bifunctor.first Seat.name) (NonEmpty.toList seated))
      seatOf label = maybe (Left (Failure.MkUnknownMonarch label)) Right (Map.lookup label ids)
   in case (boardFailure ids board, Map.lookup (Board.active board) ids, (,) <$> traverse seatOf (Board.crowns board) <*> traverse seatOf (Board.initiative board)) of
        (Just failure, _, _) -> pure (Left failure)
        (_, Nothing, _) -> pure (Left (Failure.MkUnknownActivePlayer (Board.active board)))
        (_, _, Left failure) -> pure (Left failure)
        (Nothing, Just active, Right (crowns, initiative)) -> do
          let settings =
                GameSettings.MkGameSettings
                  { GameSettings.attackOption = Board.attackOption board,
                    GameSettings.brawl = Board.brawl board,
                    GameSettings.sharedTeamTurns = Board.sharedTeamTurns board,
                    GameSettings.sharedTeamLife = Board.sharedTeamLife board,
                    GameSettings.deployCreatures = Board.deployCreatures board,
                    GameSettings.twoHeadedGiant = Board.twoHeadedGiant board,
                    GameSettings.alternatingTeams = Board.alternatingTeams board,
                    GameSettings.ante = Board.ante board,
                    GameSettings.singlePlanarDeck = False,
                    GameSettings.format = Nothing,
                    GameSettings.grandMelee = False,
                    GameSettings.teams =
                      Teams.MkTeams
                        ( Map.fromList
                            ( do
                                (seat, pid) <- NonEmpty.toList seated
                                Just team <- [Seat.team seat]
                                pure (pid, team)
                            )
                        ),
                    GameSettings.rangeOfInfluence =
                      RangeOfInfluence.MkRangeOfInfluence
                        ( Map.fromList
                            ( do
                                (seat, pid) <- NonEmpty.toList seated
                                Just range <- [Seat.range seat]
                                pure (pid, range)
                            )
                        ),
                    GameSettings.emperors =
                      Emperors.MkEmperors
                        ( Map.fromList
                            ( do
                                (seat, pid) <- NonEmpty.toList seated
                                Monad.guard (Seat.emperor seat)
                                Just team <- [Seat.team seat]
                                pure (team, pid)
                            )
                        )
                  }
              base = Setup.gameWith settings (fmap snd seated)
              misseat = Seating.misseated base >>= \pid -> fmap (Seat.name . fst) (Foldable.find ((== pid) . snd) (NonEmpty.toList seated))
              lives = Map.fromList (fmap (\(seat, pid) -> (pid, Seat.life seat)) (NonEmpty.toList seated))
              counters = Map.fromList (fmap (\(seat, pid) -> (pid, Seat.counters seat)) (NonEmpty.toList seated))
              orders = Map.fromList (fmap (\(seat, pid) -> (pid, Seat.graveyardOrder seat)) (NonEmpty.toList seated))
              notes = Map.fromList (fmap (\(seat, pid) -> (pid, Seat.draftNotes seat)) (NonEmpty.toList seated))
              speeds = Map.fromList (fmap (\(seat, pid) -> (pid, Seat.speed seat)) (NonEmpty.toList seated))
              eventTeams = Map.fromList (fmap (\(seat, pid) -> (pid, Seat.eventTeam seat)) (NonEmpty.toList seated))
              positioned =
                base
                  { GameState.turn =
                      (GameState.turn base)
                        { TurnRegisters.activePlayer = active,
                          TurnRegisters.turnNumber = Board.turn board,
                          TurnRegisters.phase = Board.phase board,
                          TurnRegisters.remaining = Seq.drop 1 (Seq.dropWhileL (/= Board.phase board) (Seq.fromList Turn.allPhases))
                        },
                    GameState.turnsBegun = Map.singleton TurnKind.AnyTurn (turnsBegunBy base active (Board.turn board)),
                    GameState.manaPool =
                      Map.fromList
                        (fmap (\(seat, pid) -> (pid, Mana.Type.MkMana (fmap ManaUnit.plain (Seat.manaPool seat)))) (filter (\(seat, _) -> not (Foldable.null (Seat.manaPool seat))) (NonEmpty.toList seated))),
                    GameState.players = Map.mapWithKey (\pid p -> p {Player.life = Map.findWithDefault (Player.life p) pid lives, Player.counters = Map.findWithDefault (Player.counters p) pid counters, Player.graveyardOrder = Map.findWithDefault (Player.graveyardOrder p) pid orders, Player.draftNotes = Map.findWithDefault (Player.draftNotes p) pid notes, Player.speed = Map.findWithDefault (Player.speed p) pid speeds, Player.eventTeam = Map.findWithDefault (Player.eventTeam p) pid eventTeams}) (GameState.players base),
                    GameState.crowns = crowns,
                    GameState.initiative = initiative
                  }
          case misseat of
            Just label -> pure (Left (Failure.MkMisseated label))
            Nothing -> do
              seatsPlaced <- placeSeats registry (NonEmpty.toList seated) (Staged.MkStaged positioned ids Map.empty)
              placed <- either (pure . Left) (placeStack registry board) seatsPlaced
              withDecks <- either (pure . Left) (recordOutsideCards registry (NonEmpty.toList seated)) placed
              pure (fmap (designateDefenders . settleStartingLife) (withDecks >>= recordStickerSheets registry (NonEmpty.toList seated) >>= attachAll (placementsOf board) >>= stickerAll (placementsOf board)))

-- | CR 500.7: each seat's turns of the game on a board that starts at `turn`
-- with `active`'s turn, as an ordinary rotation with no extra turn taken would
-- have counted them as TurnKind.AnyTurn -- one turn per team under CR 805.4's option.
turnsBegunBy :: GameState.GameState -> PlayerId.PlayerId -> Natural.Type.Natural -> Map.Map PlayerId.PlayerId Natural.Type.Natural
turnsBegunBy gs active turn =
  let order = GameState.seating gs
      -- One seat per turn of the rotation: the first of each sharing group.
      takers = filter (\p -> Foldable.find (Turn.sharesTurn gs p) order == Just p) order
      rotation = Natural.length takers
      indexOf p = fmap Int.toNaturalSaturating (List.findIndex (Turn.sharesTurn gs p) takers)
      position = Maybe.fromMaybe 0 (indexOf active)
      -- The turns, counting back from `turn`, that fall to the taker at `index`.
      count index =
        let back = mod (position + rotation - index) rotation
         in if back < turn then div (turn - 1 - back) rotation + 1 else 0
   in Map.fromList
        ( do
            p <- order
            Just index <- [indexOf p]
            pure (p, count index)
        )

-- | CR 103.4 / 119.1: each seat's starting life total, as setup would have
-- recorded it from the board's settings, seat count and command zone.
settleStartingLife :: Staged.Staged -> Staged.Staged
settleStartingLife board =
  let gs = Staged.state board
      seats = Foldable.length (GameState.seating gs)
      record pid p = p {Player.startingLife = Setup.startingLifeOf (MatchScope.settings (GameState.match gs)) seats pid (Player.commander p) (Setup.lifeModifierOf pid gs)}
   in board {Staged.state = gs {GameState.players = Map.mapWithKey record (GameState.players gs)}}

-- | CR 103.2a / 400.11a / 309.2: each seat's starting deck, cards outside the
-- game and dungeons, as setup would have recorded them, each card interned as
-- a placement's is.
recordOutsideCards :: (Monad m) => Registry.Registry m -> [(Seat.Seat, PlayerId.PlayerId)] -> Staged.Staged -> m (Either Failure.ScenarioFailure Staged.Staged)
recordOutsideCards registry seated board =
  let decks = do
        (seat, pid) <- seated
        (name, count) <- Map.toAscList (Seat.startingDeck seat)
        pure (pid, name, \printingId p -> p {Player.startingDeck = Map.insertWith (+) printingId count (Player.startingDeck p)})
      outside = do
        (seat, pid) <- seated
        (name, count) <- Map.toAscList (Seat.outsideTheGame seat)
        pure (pid, name, \printingId p -> p {Player.outsideTheGame = Map.insertWith (+) printingId count (Player.outsideTheGame p)})
      dungeons = do
        (seat, pid) <- seated
        name <- Set.toAscList (Seat.dungeons seat)
        pure (pid, name, \printingId p -> p {Player.dungeons = Set.insert printingId (Player.dungeons p)})
      record next (pid, name, stamp) = case next of
        Left failure -> pure (Left failure)
        Right sofar -> do
          found <- Registry.fetchCard registry name
          pure $ case found of
            Left corpus -> Left (Failure.MkInvalidCorpus corpus)
            Right Nothing -> Left (Failure.MkUnknownCard name)
            Right (Just card) ->
              let (printingId, interned) = Game.intern (Printing.ofCard card) (Staged.state sofar)
               in Right sofar {Staged.state = interned {GameState.players = Map.adjust (stamp printingId) pid (GameState.players interned)}}
   in Foldable.foldlM record (Right board) (decks <> outside <> dungeons)

-- | CR 123.2: each seat's sticker sheets, by name, every one chosen, as the
-- sheets CR 103.2d's draw kept.
recordStickerSheets :: Registry.Registry m -> [(Seat.Seat, PlayerId.PlayerId)] -> Staged.Staged -> Either Failure.ScenarioFailure Staged.Staged
recordStickerSheets registry seated board =
  let sheetNamed name = maybe (Left (Failure.MkUnknownStickerSheet name)) Right (Registry.stickerSheetNamed registry name)
      record sofar (seat, pid) = do
        sheets <- traverse sheetNamed (Seat.stickerSheets seat)
        let bring p = p {Player.stickerSheets = sheets, Player.chosenStickerSheets = Set.fromList (zipWith const [0 ..] (Foldable.toList sheets))}
            gs = Staged.state sofar
        pure sofar {Staged.state = gs {GameState.players = Map.adjust bring pid (GameState.players gs)}}
   in Foldable.foldlM record board seated

-- | CR 506.2 / CR 507.1: a board past the beginning of combat has its defending
-- players settled already, so the turn-based action that step would have taken
-- is taken here. The engine's own answer picks among defenders.
designateDefenders :: Staged.Staged -> Staged.Staged
designateDefenders board = case TurnRegisters.phase (GameState.turn (Staged.state board)) of
  Phase.Combat step
    | step > CombatStep.BeginningOfCombat ->
        board {Staged.state = snd (Engine.runGamePure quietAnswer (Staged.state board) Combat.designateDefenders)}
  _ -> board

quietAnswer :: Prompt.Type.Prompt r -> r
quietAnswer p = case p of
  Prompt.Type.ChooseAction {} -> Action.Pass
  _ -> Script.declining p

-- | Every placement on the board, in placement order: the seats', then the
-- stack's from the bottom up.
placementsOf :: Board.Board -> [Placement.Placement]
placementsOf board =
  Foldable.concatMap (Foldable.concatMap (\(_, _, placements) -> Foldable.toList placements) . zonesOf) (NonEmpty.toList (Board.seats board))
    <> fmap StackPlacement.placement (stackUpward board)

-- | CR 405.2: the board's spells in the order they go on the stack, the
-- bottom one first.
stackUpward :: Board.Board -> [StackPlacement.StackPlacement]
stackUpward = reverse . Foldable.toList . Board.stack

-- | Each spell on the board's stack, by its owner, the top one placed last.
placeStack :: (Monad m) => Registry.Registry m -> Board.Board -> Staged.Staged -> m (Either Failure.ScenarioFailure Staged.Staged)
placeStack registry board seated =
  let placeOne next spell = case next of
        Left failure -> pure (Left failure)
        Right sofar -> case Map.lookup (StackPlacement.owner spell) (Staged.seats sofar) of
          Nothing -> pure (Left (Failure.MkUnknownOwner (StackPlacement.owner spell)))
          Just owner -> do
            placed <- placeAll registry Zone.Stack Nothing owner [StackPlacement.placement spell] sofar
            pure (placed >>= announcePlaced (StackPlacement.placement spell))
   in Foldable.foldlM placeOne (Right seated) (stackUpward board)

-- | CR 601.2b-c: the spell just placed holds the modes its selection forces,
-- as a cast would have stamped them. A board names no mode or target, so a
-- spell that would have asked for either is rejected rather than placed
-- unannounced.
announcePlaced :: Placement.Placement -> Staged.Staged -> Either Failure.ScenarioFailure Staged.Staged
announcePlaced placement board =
  let gs = Staged.state board
      -- Staging mints ids in placement order (attachAll), so the spell is the
      -- newest object.
      placed = do
        (oid, _) <- Map.lookupMax (GameState.objects gs)
        face <- Projection.spellFaceOf oid gs
        pure (oid, face)
   in case placed of
        Nothing -> Right board
        Just (oid, face) ->
          let modal = Face.spell face
              everyMode = Set.fromList (fmap ModeIndex.MkModeIndex (take (Seq.length (Modal.Type.modes modal)) [0 ..]))
           in case Modal.forcedSelection everyMode (Modal.Type.selection modal) of
                Just chosen
                  | Map.null (Engine.Card.modesTargetSlots chosen face) ->
                      let stamp obj = obj {Object.bindings = Map.union (Object.bindings obj) (Binding.fromChoices Map.empty Nothing chosen)}
                       in Right board {Staged.state = gs {GameState.objects = Map.adjust stamp oid (GameState.objects gs)}}
                _ -> Left (Failure.MkUnannouncedSpell (Placement.card placement))

-- | A seat's zones in the order they are placed, which is creation order, each
-- supplementary deck last and in the command zone (CR 718.2 / 904.3).
zonesOf :: Seat.Seat -> [(Zone.Zone, Maybe SideDeck.SideDeck, Seq.Seq Placement.Placement)]
zonesOf seat =
  [ (Zone.Battlefield, Nothing, Seat.battlefield seat),
    (Zone.Hand, Nothing, Seat.hand seat),
    (Zone.Graveyard, Nothing, Seat.graveyard seat),
    (Zone.Library, Nothing, Seat.library seat),
    (Zone.Exile, Nothing, Seat.exile seat),
    (Zone.Command, Nothing, Seat.command seat),
    (Zone.Ante, Nothing, Seat.ante seat)
  ]
    <> fmap (\(kind, placements) -> (Zone.Command, Just kind, placements)) (Map.toAscList (Seat.sideDecks seat))

boardFailure :: Map.Map Label.Label PlayerId.PlayerId -> Board.Board -> Maybe Failure.ScenarioFailure
boardFailure ids board =
  let seats = NonEmpty.toList (Board.seats board)
      placements = placementsOf board
      labels = fmap Seat.name seats <> Maybe.mapMaybe Placement.label placements
      counts = Map.fromListWith (+) (fmap (\label -> (label, 1 :: Natural.Type.Natural)) labels)
      duplicate = fmap fst (Foldable.find ((> 1) . snd) (Map.toAscList counts))
      unknownController = Foldable.find (\label -> not (Map.member label ids)) (Maybe.mapMaybe Placement.controller placements)
      unknownProtector = Foldable.find (\label -> not (Map.member label ids)) (Maybe.mapMaybe Placement.protector placements)
      -- CR 809.2: one emperor per team, and an emperor is on one.
      emperors = filter Seat.emperor seats
      illegalEmperor = Foldable.find (maybe True (\team -> Foldable.length (filter ((== Just team) . Seat.team) emperors) > 1) . Seat.team) emperors
      -- CR 810.4: one total per team, so every member shows the same one.
      unsharedLife = Foldable.find (\seat -> Board.sharedTeamLife board && Foldable.any (\other -> Maybe.isJust (Seat.team seat) && Seat.team other == Seat.team seat && Seat.life other /= Seat.life seat) seats) seats
   in case duplicate of
        Just label -> Just (Failure.MkDuplicateLabel label)
        Nothing -> case unknownController of
          Just label -> Just (Failure.MkUnknownController label)
          Nothing -> case unknownProtector of
            Just label -> Just (Failure.MkUnknownProtector label)
            Nothing -> case illegalEmperor of
              Just seat -> Just (Failure.MkIllegalEmperor (Seat.name seat))
              Nothing -> fmap (Failure.MkUnsharedLife . Seat.name) unsharedLife

placeSeats :: (Monad m) => Registry.Registry m -> [(Seat.Seat, PlayerId.PlayerId)] -> Staged.Staged -> m (Either Failure.ScenarioFailure Staged.Staged)
placeSeats registry seated board = case seated of
  [] -> pure (Right board)
  (seat, pid) : rest -> do
    let placeZone next (zone, deck, placements) = case next of
          Left failure -> pure (Left failure)
          Right sofar -> placeAll registry zone deck pid (Foldable.toList placements) sofar
    placed <- Foldable.foldlM placeZone (Right board) (zonesOf seat)
    case placed of
      Left failure -> pure (Left failure)
      Right next -> placeSeats registry rest next

-- | CR 301.5 / 303.4: each placement naming a host is attached to it, once
-- every object exists, and only where Parun.Engine.Attach would allow it. Staging
-- creates one object per placement, in placementsOf's order, so the two zip.
attachAll :: [Placement.Placement] -> Staged.Staged -> Either Failure.ScenarioFailure Staged.Staged
attachAll placements board =
  let attachOne sofar (oid, placement) = case Placement.attached placement of
        Nothing -> Right sofar
        Just host ->
          let gs = Staged.state sofar
              destination = case (Map.lookup host (Staged.objects sofar), Map.lookup host (Staged.seats sofar)) of
                (Just hostId, _) -> Just (Recipient.ToObject hostId)
                (_, Just pid) -> Just (Recipient.ToPlayer pid)
                _ -> Nothing
           in case destination >>= \recipient -> Attach.attachmentFor oid recipient gs of
                Nothing -> Left (Failure.MkIllegalAttachment host)
                Just recipient ->
                  Right sofar {Staged.state = gs {GameState.objects = Map.adjust (\obj -> obj {Object.attachedTo = Just recipient}) oid (GameState.objects gs)}}
   in Foldable.foldlM attachOne board (zip (Map.keys (GameState.objects (Staged.state board))) placements)

-- | CR 123.1: each placement's stickers go on its object, staged as
-- Parun.Engine.Sticker.put writes them, without its event. Run once the sheets
-- are recorded; zips with the objects as attachAll does.
stickerAll :: [Placement.Placement] -> Staged.Staged -> Either Failure.ScenarioFailure Staged.Staged
stickerAll placements board =
  let stickerOne sofar (oid, placement) = Foldable.foldlM (stickerPut oid) sofar (Placement.stickers placement)
      stickerPut oid sofar placed = case Map.lookup (PlacedSticker.owner placed) (Staged.seats sofar) of
        Nothing -> Left (Failure.MkUnknownOwner (PlacedSticker.owner placed))
        Just pid ->
          let gs = Staged.state sofar
              ref = StickerRef.MkStickerRef {StickerRef.owner = pid, StickerRef.sheet = PlacedSticker.sheet placed, StickerRef.kind = PlacedSticker.kind placed, StickerRef.index = PlacedSticker.index placed}
              printed = do
                player <- Map.lookup pid (GameState.players gs)
                sheet <- Seq.lookup (Natural.toIntSaturating (PlacedSticker.sheet placed)) (Player.stickerSheets player)
                pure (Foldable.elem ref (StickerSupply.refsOn pid (PlacedSticker.sheet placed) sheet))
           in if printed == Just True
                then Right sofar {Staged.state = Sticker.stage oid ref (PlacedSticker.position placed) gs}
                else Left (Failure.MkUnknownPlacedSticker placed)
   in Foldable.foldlM stickerOne board (zip (Map.keys (GameState.objects (Staged.state board))) placements)

placeAll :: (Monad m) => Registry.Registry m -> Zone.Zone -> Maybe SideDeck.SideDeck -> PlayerId.PlayerId -> [Placement.Placement] -> Staged.Staged -> m (Either Failure.ScenarioFailure Staged.Staged)
placeAll registry zone deck owner placements board = case placements of
  [] -> pure (Right board)
  placement : rest -> do
    found <- Registry.fetchCard registry (Placement.card placement)
    case found of
      Left corpus -> pure (Left (Failure.MkInvalidCorpus corpus))
      Right Nothing -> pure (Left (Failure.MkUnknownCard (Placement.card placement)))
      Right (Just _) | Placement.token placement && zone /= Zone.Battlefield -> pure (Left (Failure.MkTokenOffBattlefield (Placement.card placement)))
      Right (Just card) | Just name <- Placement.face placement, Maybe.isNothing (Engine.Card.faceNamed name card) -> pure (Left (Failure.MkUnknownFace (Placement.card placement) name))
      Right (Just _) | Maybe.isJust (Placement.exiledWith placement) && zone /= Zone.Exile -> pure (Left (Failure.MkExiledWithOutsideExile (Placement.card placement)))
      Right (Just card) -> do
        let (printingId, interned) = Game.intern ((Printing.ofCard card) {Printing.lights = Placement.lights placement, Printing.circled = Placement.circled placement}) (Staged.state board)
            (oid, inZone) = Setup.placeCard zone owner printingId interned
            placedCard = maybe inZone (\kind -> Setup.intoSideDeck kind owner oid inZone) deck
            -- CR 903.3: a commander is designated by its card identity, which
            -- every object the card becomes carries.
            placed = case Game.lookupObject oid placedCard >>= Object.identity of
              Just identity | Placement.commander placement -> placedCard {GameState.players = Map.adjust (\p -> p {Player.commander = Set.insert identity (Player.commander p)}) owner (GameState.players placedCard)}
              _ -> placedCard
            controller = Maybe.fromMaybe owner (Placement.controller placement >>= \label -> Map.lookup label (Staged.seats board))
            adjust obj =
              obj
                { Object.enteredUnder = if controller == owner then Nothing else Just controller,
                  Object.tapped = Placement.tapped placement,
                  Object.damage = Placement.damage placement,
                  Object.sickness = case Placement.readiness placement of
                    Readiness.Sick -> Sickness.Sick
                    Readiness.Ready -> Sickness.Settled controller,
                  -- Object.counterTimestamps stays empty: CR 613.7c then reads
                  -- every placed counter as old as its permanent.
                  Object.counters = Placement.counters placement,
                  Object.source = if Placement.token placement then Source.OfToken printingId else Object.source obj,
                  -- CR 712.6d: showing a named face, as an entry transformed
                  -- leaves it; Object.turnedOverAt stays Nothing, nothing
                  -- having turned it over.
                  Object.face = Placement.face placement,
                  Object.facing = maybe Facing.FaceUp facingFor (Placement.faceDown placement),
                  Object.protector = Placement.protector placement >>= \label -> Map.lookup label (Staged.seats board),
                  Object.designations = Placement.designations placement
                }
            next =
              board
                { Staged.state =
                    placed
                      { GameState.objects = Map.adjust adjust oid (GameState.objects placed),
                        -- CR 607.2n, as Setup.createDeck records it.
                        GameState.exiledBeforeGame = maybe id (Map.insert oid) (Placement.exiledWith placement) (GameState.exiledBeforeGame placed)
                      },
                  Staged.objects = Foldable.foldr (\label -> Map.insert label oid) (Staged.objects board) (Placement.label placement)
                }
        placeAll registry zone deck owner rest next

-- | CR 708.2: a placed face-down permanent's status, listing what the rules
-- that allowed it list -- CR 702.168b's and CR 701.58a's ward {2}, else CR
-- 708.2a's.
facingFor :: FaceDownReason.FaceDownReason -> Facing.Facing
facingFor reason =
  let listing = Facing.FaceDown FaceDownState.MkFaceDownState {FaceDownState.reason = reason, FaceDownState.listed = FaceDownCharacteristics.disguisedValue, FaceDownState.turnsUpBefore = Set.empty}
   in case reason of
        FaceDownReason.Disguised -> listing
        FaceDownReason.Cloaked -> listing
        _ -> Facing.faceDown reason

-- Answering -------------------------------------------------------------------

-- | The timeline, answering every prompt the engine asks. Its checks run here
-- rather than in an observer: they share the moment's queue with its moves, so
-- a check behind a refused move (CR 734.1) runs only once that move is taken.
scripted :: Answerer.Answerer (Asked.Asked GameState.GameState) Run
scripted = Answerer.MkAnswerer answerPrompt

answerPrompt :: Asked.Asked GameState.GameState r -> Run r
answerPrompt asked = do
  State.modify' (\rehearsal -> rehearsal {stopHere = Just (\index timed -> Stop.MkBefore index timed asked)})
  concededNow asked
  rehearsal <- State.get
  -- A replayed recording ends at the first prompt past its last entry; the
  -- run answers quietly to the end of the step and checks that state.
  if replaying rehearsal && Map.null (queues rehearsal) && recorded (Asked.prompt asked)
    then do
      Monad.when (Maybe.isNothing (ended rehearsal)) (State.put rehearsal {ended = Just (Asked.game asked)})
      pure (quietAnswer (Asked.prompt asked))
    else answerScheduled asked

-- | CR 104.3a: a replayed recording's last entry a seat's concession at its
-- moment now, taken at this prompt, which the recording holds no answer
-- for: the seat conceded while it was pending (Record.conceding), which
-- ends a game of two, and the run ends here. A concession made at the
-- seat's own concession question is taken there, before any prompt the
-- recording answers: the game is the recording's, so a prompt it answers
-- never comes while its last entry is that concession. PlaySpec's "a
-- concession while the other seat decides" is the proof.
concededNow :: Asked.Asked GameState.GameState r -> Run ()
concededNow asked = do
  rehearsal <- State.get
  let gs = Asked.game asked
      nesting = Natural.length (Asked.enclosing asked)
      now key = When.MkWhen (TurnRegisters.turnNumber (GameState.turn gs)) (TurnRegisters.phase (GameState.turn gs)) (When.player key) nesting == key
  case Map.toList (queues rehearsal) of
    [(key, entries)]
      | replaying rehearsal,
        recorded (Asked.prompt asked),
        [timed] <- Foldable.toList entries,
        Timed.entry timed == Entry.Do Move.Concede,
        Maybe.isNothing (Timed.source timed),
        now key ->
          popAt key 0
    _ -> pure ()

-- | Whether a recording of a played game holds this prompt's answer: not a
-- seat's standing refusal to concede (CR 104.3a), nor the interpreter's
-- questions, which the run answers from the registry.
recorded :: Prompt.Type.Prompt r -> Bool
recorded prompt = case prompt of
  Prompt.Type.Concede {} -> False
  Prompt.Type.LookUpCard {} -> False
  Prompt.Type.ReferenceCards {} -> False
  Prompt.Type.ReferenceNames {} -> False
  _ -> True

answerScheduled :: Asked.Asked GameState.GameState r -> Run r
answerScheduled asked = do
  let prompt = Asked.prompt asked
      gs = Asked.game asked
      kind = Prompt.kindOf prompt
      nesting = Natural.length (Asked.enclosing asked)
  -- CR 730.1a: the asking game's moment keys every entry from here on. A
  -- game deeper than this one has ended, so what it left waiting goes too.
  State.modify' (\rehearsal -> rehearsal {depth = nesting, awaiting = fst (Map.split (nesting + 1) (awaiting rehearsal)), audited = fst (Map.split (nesting + 1) (audited rehearsal))})
  decider <- traverse labelOf (Driver.deciderOf prompt)
  Monad.when (recorded prompt && kind /= Text.pack "ChooseAction") $ do
    runPromptChecks gs decider prompt
    State.modify' (\rehearsal -> rehearsal {promptsAsked = promptsAsked rehearsal |> (nesting, TurnRegisters.turnNumber (GameState.turn gs), decider, kind)})
  -- CR 734.1: a refused move is reversed, so the engine's next prompt is
  -- the one it answered, asked again. A prompt the move raises on its way
  -- there -- a payment's own choices, an Answer the timeline schedules,
  -- CR 734.1's ReverseManaAbilities -- leaves the refusal waiting.
  -- A triggered ability's refused targets are asked again from CR 601.2c's
  -- announcement (CR 603.3d), so AnnounceTargets re-asks a ChooseTargets.
  refusal <- State.gets refusing
  underway <- State.gets pending
  queued <- takeAnswer gs decider kind
  here <- traverse (keyAt gs) decider
  let raised = case underway of
        Just (pendingKey, _, choices) -> subChoiceFor pendingKey prompt decider choices || Maybe.isJust queued
        Nothing -> Maybe.isJust queued
  case refusal of
    Just (key, verb, answered)
      | not (asksAgain answered kind) || here /= Just key ->
          Monad.unless raised (failWith (Failure.MkUnrefusedMove key verb (Just kind)))
    _ -> State.modify' (\rehearsal -> rehearsal {refusing = Nothing})
  waiting <- State.gets pending
  undoing <- State.gets reversing
  case waiting of
    Just (key, verb, choices)
      | subChoiceFor key prompt decider choices -> answerActionChoice key verb choices asked
      -- CR 734.1: a refused action ends either reversed, the state back
      -- where it was taken, or standing, which fails the scenario.
      -- Which it is shows only once its player is asked for the next one (CR
      -- 734.2): a prompt before then can precede anything the action does.
      | Just (_, _, actor, before) <- undoing ->
          if (if atPriority prompt then reversed else unmoved) actor before gs
            then do
              Monad.when (atPriority prompt) (State.modify' (\rehearsal -> rehearsal {pending = Nothing, reversing = Nothing}))
              answerTopPrompt decider asked
            else do
              -- A prompt the refused action raises on its way to being
              -- reversed (a kicker, CR 734.1's ReverseManaAbilities) is
              -- answered by an Answer and leaves the refusal pending.
              found <- takeAnswer gs decider kind
              case found of
                Just (answerKey, index, timed) -> answerGeneric gs answerKey kind index timed prompt
                Nothing -> failWith (Failure.MkUnrefusedMove key verb (Just kind))
      -- Any other prompt means the action has finished. A choice it never
      -- asked for is a scenario error, reported here rather than at the
      -- next prompt that happens to want an answer.
      | choices /= Choices.none -> do
          -- A prompt another rule raises mid-action (a kicker, a
          -- shuffle) is answered by an Answer and leaves the action
          -- pending.
          found <- takeAnswer gs decider kind
          case found of
            Just (answerKey, index, timed) -> answerGeneric gs answerKey kind index timed prompt
            Nothing -> failWith (Failure.MkUnusedActionChoices key verb choices)
    Just {} -> do
      State.modify' (\rehearsal -> rehearsal {pending = Nothing})
      answerTopPrompt decider asked
    Nothing -> answerTopPrompt decider asked

-- | Whether a prompt opens a priority decision: the action, or the concession
-- asked ahead of it (CR 104.3a).
atPriority :: Prompt.Type.Prompt r -> Bool
atPriority prompt = case prompt of
  Prompt.Type.ChooseAction {} -> True
  Prompt.Type.Concede {} -> True
  _ -> False

-- | Whether a prompt of kind `kind` asks again what one of kind `answered`
-- asked: the same prompt, or a target choice's announcement (CR 603.3d).
asksAgain :: Text.Text -> Text.Text -> Bool
asksAgain answered kind =
  answered == kind || (answered == Text.pack "ChooseTargets" && kind == Text.pack "AnnounceTargets")

-- | Whether a prompt is one a cast or activation asks its own decider between
-- the ChooseAction that began it and its completion (CR 601.2b-h, CR 602.2b).
-- A target or mode prompt is only while the move still holds targets or modes:
-- once they are spent, or a resolution payment never held any, the next one is
-- a triggered ability's (CR 603.3c-d).
subChoiceFor :: When.When -> Prompt.Type.Prompt r -> Maybe Label.Label -> Choices.Choices -> Bool
subChoiceFor key prompt decider choices =
  let holdsTargets = Maybe.isJust (Choices.targets choices) || not (Map.null (Choices.targetsBySlot choices))
   in decider == Just (When.player key) && case prompt of
        Prompt.Type.ChooseTargets {} -> holdsTargets
        Prompt.Type.AnnounceTargets {} -> holdsTargets
        Prompt.Type.ChooseModes {} -> Maybe.isJust (Choices.modes choices)
        -- X alone: a count announced beside it (CR 601.2b) is an Answer's.
        Prompt.Type.ChooseX _ _ _ variable _ _ -> variable == Binding.variableX
        Prompt.Type.ChooseCost {} -> True
        Prompt.Type.OrderCostComponents {} -> True
        Prompt.Type.ChooseManaSource {} -> True
        Prompt.Type.ChooseExtraManaSource {} -> True
        Prompt.Type.ChooseManaYield {} -> True
        _ -> False

answerTopPrompt :: Maybe Label.Label -> Asked.Asked GameState.GameState r -> Run r
answerTopPrompt decider asked = do
  -- An Answer naming this prompt wins over its dedicated move, so a recording
  -- can answer anything one way.
  found <- case Asked.prompt asked of
    Prompt.Type.ChooseAction {} -> pure Nothing
    Prompt.Type.Concede {} -> pure Nothing
    prompt -> takeAnswer (Asked.game asked) decider (Prompt.kindOf prompt)
  case found of
    Just (key, index, timed) -> answerGeneric (Asked.game asked) key (Prompt.kindOf (Asked.prompt asked)) index timed (Asked.prompt asked)
    Nothing -> answerDedicated decider asked

answerDedicated :: Maybe Label.Label -> Asked.Asked GameState.GameState r -> Run r
answerDedicated decider asked =
  let prompt = Asked.prompt asked
      gs = Asked.game asked
      kind = Prompt.kindOf prompt
      unscheduled offers = do
        nesting <- State.gets depth
        failWith (Failure.MkUnscheduledPrompt nesting (TurnRegisters.turnNumber (GameState.turn gs)) (TurnRegisters.phase (GameState.turn gs)) decider kind offers)
   in case prompt of
        Prompt.Type.ChooseAction who _ actions -> answerActionPrompt gs (Decider.unwrap who) actions prompt
        -- CR 108.1: the interpreter's question, answered from the reference.
        Prompt.Type.LookUpCard name -> lookUp name
        Prompt.Type.ReferenceCards predicate amount -> fmap (Interpreter.referenceCards gs predicate amount) (referenceWhole Whole)
        Prompt.Type.ReferenceNames reading predicate -> fmap (Interpreter.referenceNames gs reading predicate) (referenceWhole (if Engine.Filter.readsCharacteristicsOnly predicate then Characteristics else Whole))
        -- CR 724.6: keyed on the conceding player, whom no one decides for.
        -- Taken at the question asked where the player would act at
        -- priority, as theirs or as Grand Melee's player without it (CR
        -- 807.5a), not where every other player is asked theirs too
        -- (Parun.Engine.Engine.offerConcessions), so a concession waits for
        -- the moves of others the timeline puts first.
        Prompt.Type.Concede pid -> do
          key <- whenOf gs pid
          found <- takeMove key
          let ownTurn = TurnRegisters.priority (GameState.turn gs) == Just pid || not (GrandMelee.eligible gs pid)
          case found of
            Just (index, timed)
              | ownTurn,
                Timed.entry timed == Entry.Do Move.Concede -> case Timed.source timed of
                  Just ref -> failWith (Failure.MkUnexpectedQualifier key kind ref)
                  Nothing -> do
                    popAt key index
                    pure Concession.Concedes
            _ -> pure Concession.Continues
        Prompt.Type.ChooseDefender who _ candidates -> do
          key <- whenOf gs (Decider.unwrap who)
          offers <- fmap (fmap Label.unwrap) (traverse labelOf (NonEmpty.toList candidates))
          onEntry unscheduled key kind offers (takeUnqualified key kind) $ \verb -> case verb of
            Move.ChooseDefender label -> Just $ do
              pid <- resolvePlayer label
              if Foldable.elem pid candidates
                then pure pid
                else failWith (Failure.MkActionNotOffered key verb offers)
            _ -> Nothing
        Prompt.Type.DeclareAttackers who _ candidates -> do
          key <- whenOf gs (Decider.unwrap who)
          offers <- describeAll gs candidates
          onEntry unscheduled key kind offers (takeUnqualified key kind) $ \verb -> case verb of
            Move.Attack refs -> Just (fmap Foldable.toList (traverse (resolveOffered gs key kind candidates) refs))
            _ -> Nothing
        Prompt.Type.ChooseAttackTarget who _ source candidates -> do
          key <- whenOf gs (Decider.unwrap who)
          offers <- traverse (describeTarget gs) (NonEmpty.toList candidates)
          onEntry unscheduled key kind offers (takeForSource gs key source) $ \verb -> case verb of
            Move.ChooseAttackTarget ref -> Just $ do
              target <- resolveEither ref gs
              let matches candidate = case (target, candidate) of
                    (Left pid, AttackTarget.OfPlayer other) -> pid == other
                    (Right oid, AttackTarget.OfPlaneswalker other) -> oid == other
                    (Right oid, AttackTarget.OfBattle other) -> oid == other
                    _ -> False
              case Foldable.find matches candidates of
                Just chosen -> pure chosen
                Nothing -> failWith (Failure.MkActionNotOffered key verb offers)
            _ -> Nothing
        Prompt.Type.DeclareBlockers who _ blockers attackers -> do
          let candidates = fmap fst blockers <> attackers
          key <- whenOf gs (Decider.unwrap who)
          offers <- describeAll gs candidates
          onEntry unscheduled key kind offers (takeUnqualified key kind) $ \verb -> case verb of
            Move.Block blocks -> Just (fmap Map.fromList (traverse (resolveBlock gs key kind candidates) (Map.toAscList blocks)))
            _ -> Nothing
        -- CR 510.1c-d: an assignment that does not divide the creature's power
        -- among what it was offered deals nothing, so it fails here; a probe
        -- of that is an Answer flagged unoffered. CR 702.19b-c's trample gates
        -- are the engine's alone, judged over the whole step (CR 510.1e).
        Prompt.Type.AssignCombatDamage who _ source thresholds _ _ _ -> do
          key <- whenOf gs (Decider.unwrap who)
          let offered = Map.keysSet thresholds
          offers <- describeAll gs (Maybe.mapMaybe Recipient.objectOf (Set.toList offered))
          onEntry unscheduled key kind offers (takeForSource gs key source) $ \verb -> case verb of
            Move.AssignDamage assignment -> Just $ do
              chosen <- fmap Map.fromList (traverse (resolveDamage gs key kind offered) (Map.toAscList assignment))
              Monad.unless (withinOffer prompt chosen) (failWith (Failure.MkUnofferedAnswer key verb kind))
              pure chosen
            _ -> Nothing
        -- CR 603.3b: every entry named by its source, a repeated source taking
        -- its entries in the order offered; the engine wants their positions.
        Prompt.Type.OrderTriggers who _ entries -> do
          key <- whenOf gs (Decider.unwrap who)
          offers <- traverse (describeTriggerSource gs . TriggerEntry.source) entries
          onEntry unscheduled key kind offers (takeUnqualified key kind) $ \verb -> case verb of
            Move.OrderTriggers named -> Just (orderTriggers gs key verb offers entries (Foldable.toList named))
            _ -> Nothing
        -- A target prompt outside a cast or activation, a triggered ability's
        -- most often (CR 603.3d), keyed like ChooseOptional below.
        Prompt.Type.ChooseTargets who _ asking offered -> do
          key <- whenOf gs (Decider.unwrap who)
          let named = Maybe.fromMaybe asking (Game.abilitySourceOf asking gs)
              select = takeForSource gs key named
          onEntry unscheduled key kind [] select $ \verb -> case verb of
            Move.ChooseTargets chosen -> Just $ do
              knownSlots gs key verb asking chosen
              refusal <- State.gets refusing
              if refusal == Just (key, verb, kind)
                then refuseTargets gs key verb offered chosen select
                else resolveSlots gs key verb offered chosen
            _ -> Nothing
        -- CR 601.2c's announcement, answered from the ChooseTargets entry that
        -- will name the targets, which stays queued for that prompt unless the
        -- announcement leaves none to ask (forcedAnnouncement).
        Prompt.Type.AnnounceTargets who _ asking offered -> do
          key <- whenOf gs (Decider.unwrap who)
          let named = Maybe.fromMaybe asking (Game.abilitySourceOf asking gs)
              -- A refused entry naming a target no slot offers, or a count
              -- outside a slot's range (a slot it omits naming 0), is refused
              -- already, so the announcement reads the entry after it.
              announce = do
                found <- takeForSource gs key named
                case found of
                  Just (index, timed) -> case Timed.entry timed of
                    Entry.Do verb@(Move.ChooseTargets chosen) -> do
                      knownSlots gs key verb asking chosen
                      counts <- announceSlots key verb offered chosen
                      forced <- forcedAnnouncement gs key verb offered chosen counts
                      Monad.when forced (popAt key index)
                      pure counts
                    Entry.Refuse verb@(Move.ChooseTargets chosen) -> do
                      knownSlots gs key verb asking chosen
                      everyOffered <- offersAll gs offered chosen
                      if everyOffered && countsOffered offered chosen
                        then announceCounts key verb offered chosen
                        else popAt key index >> announce
                    entry -> failWith (Failure.MkUnexpectedPrompt key entry kind [])
                  Nothing -> unscheduled []
          announce
        -- Keyed by what is resolving, since two "may"s can share a moment: the
        -- spell, or the object an ability came from (CR 113.7), which is what
        -- a board can label.
        Prompt.Type.ChooseOptional who _ resolving _ _ _ -> do
          key <- whenOf gs (Decider.unwrap who)
          let named = Maybe.fromMaybe resolving (Game.abilitySourceOf resolving gs)
          onEntry unscheduled key kind [] (takeForSource gs key named) $ \verb -> case verb of
            Move.ChooseOptional decision -> Just (pure decision)
            _ -> Nothing
        -- CR 734.1's "may also reverse", answered by a ChooseOptional naming no
        -- source: Exercises reverses the mana abilities, Declines keeps them.
        Prompt.Type.ReverseManaAbilities who _ _ -> do
          key <- whenOf gs (Decider.unwrap who)
          onEntry unscheduled key kind [] (takeUnqualified key kind) $ \verb -> case verb of
            Move.ChooseOptional decision -> Just (pure decision)
            _ -> Nothing
        -- CR 118.12a: keyed like ChooseOptional, by the object offering the cost.
        -- Paying leaves the move's choices pending for the payment's own prompts.
        Prompt.Type.ChooseToPay who _ offering _ _ _ -> do
          key <- whenOf gs (Decider.unwrap who)
          let named = Maybe.fromMaybe offering (Game.abilitySourceOf offering gs)
          onEntry unscheduled key kind [] (takeForSource gs key named) $ \verb -> case verb of
            Move.ChooseToPay paying -> Just $ do
              Monad.when (Paying.decision paying == PaymentDecision.Pays) $
                State.modify' (\rehearsal -> rehearsal {pending = Just (key, verb, Paying.choices paying)})
              pure (Paying.decision paying)
            _ -> Nothing
        -- CR 612.1's text change, keyed like ChooseOptional by what applies it.
        Prompt.Type.ChooseWordSwap who _ applying _ _ _ -> do
          key <- whenOf gs (Decider.unwrap who)
          let named = Maybe.fromMaybe applying (Game.abilitySourceOf applying gs)
          onEntry unscheduled key kind [] (takeForSource gs key named) $ \verb -> case verb of
            Move.ChooseWordSwap swap -> Just (pure (ChangeWord.from swap, ChangeWord.to swap))
            _ -> Nothing
        -- CR 707.5 / 614.12a: keyed by the object entering as the copy; an
        -- unoffered permanent fails rather than reaching the engine.
        Prompt.Type.ChooseCopyTarget who _ entering candidates -> do
          key <- whenOf gs (Decider.unwrap who)
          offers <- describeAll gs candidates
          onEntry unscheduled key kind offers (takeForSource gs key entering) $ \verb -> case verb of
            Move.ChooseCopyTarget chosen -> Just (traverse (resolveOffered gs key kind candidates) chosen)
            _ -> Nothing
        -- CR 614.1a's optional redirect, a "may" keyed by the redirect's own
        -- source like ChooseOptional above.
        Prompt.Type.ChooseRedirect who _ source _ -> do
          key <- whenOf gs (Decider.unwrap who)
          onEntry unscheduled key kind [] (takeForSource gs key source) $ \verb -> case verb of
            Move.ChooseOptional decision -> Just (pure decision)
            _ -> Nothing
        -- CR 510.1b-c's "may", keyed by the creature assigning like
        -- AssignCombatDamage above.
        Prompt.Type.ChooseCombatDamageOption who _ source _ -> do
          key <- whenOf gs (Decider.unwrap who)
          onEntry unscheduled key kind [] (takeForSource gs key source) $ \verb -> case verb of
            Move.ChooseOptional decision -> Just (pure decision)
            _ -> Nothing
        -- CR 614.1a's optional substitution, ChooseRedirect's keying.
        Prompt.Type.ChooseSubstitute who _ source -> do
          key <- whenOf gs (Decider.unwrap who)
          onEntry unscheduled key kind [] (takeForSource gs key source) $ \verb -> case verb of
            Move.ChooseOptional decision -> Just (pure decision)
            _ -> Nothing
        -- The order named is the whole group, each object once; the engine
        -- wants it as positions in the group it offered.
        Prompt.Type.OrderTimestamps who _ group -> do
          key <- whenOf gs (Decider.unwrap who)
          offers <- describeAll gs group
          onEntry unscheduled key kind offers (takeUnqualified key kind) $ \verb -> case verb of
            Move.OrderTimestamps refs -> Just $ do
              chosen <- traverse (resolveOffered gs key kind group) (Foldable.toList refs)
              if List.sort chosen == List.sort group
                then pure (Maybe.mapMaybe (\oid -> List.elemIndex oid group >>= Int.toNatural) chosen)
                else failWith (Failure.MkActionNotOffered key verb offers)
            _ -> Nothing
        _ -> unscheduled []

-- | The first Answer naming this prompt at its moment: the decider's, or the
-- active player's for a prompt nobody decides (a shuffle, a die).
takeAnswer :: GameState.GameState -> Maybe Label.Label -> Text.Text -> Run (Maybe (When.When, Int, Timed.Timed))
takeAnswer gs decider kind = do
  key <- deciderKey gs decider
  let names timed = case Timed.entry timed of
        Entry.Do (Move.Answer answer) -> Answer.prompt answer == kind
        Entry.Refuse (Move.Answer answer) -> Answer.prompt answer == kind
        _ -> False
  entries <- queueAt key
  pure (fmap (\(index, timed) -> (key, index, timed)) (Foldable.find (names . snd) (zip [0 ..] (Foldable.toList entries))))

-- | The key a prompt's entries carry: its decider's, or the active player's
-- for a prompt nobody decides.
deciderKey :: GameState.GameState -> Maybe Label.Label -> Run When.When
deciderKey gs decider = keyAt gs =<< maybe (labelOf (TurnRegisters.activePlayer (GameState.turn gs))) pure decider

-- | The key an entry for `label` carries now: the asking game's turn and step,
-- at its depth (CR 730.1a).
keyAt :: GameState.GameState -> Label.Label -> Run When.When
keyAt gs label = fmap (When.MkWhen (TurnRegisters.turnNumber (GameState.turn gs)) (TurnRegisters.phase (GameState.turn gs)) label) (State.gets depth)

answerGeneric :: GameState.GameState -> When.When -> Text.Text -> Int -> Timed.Timed -> Prompt.Type.Prompt r -> Run r
answerGeneric gs key kind index timed prompt =
  let decodeAnswer verb answer =
        let resolve needs = case needs of
              Reply.Done a -> pure a
              Reply.Failed problem -> failWith (Failure.MkUnexpectedActionChoice key verb (kind <> Text.pack ": " <> problem) [])
              Reply.NeedObject ref k -> resolveObject ref gs >>= resolve . k
              Reply.NeedPlayer label k -> resolvePlayer label >>= resolve . k
         in resolve (Reply.decode (Reply.shapeOf prompt) (Answer.with answer))
   in case Timed.entry timed of
        Entry.Do verb@(Move.Answer answer) -> do
          popAt key index
          chosen <- decodeAnswer verb answer
          allowed <- legalAnswer gs prompt chosen
          -- An answer outside the offer reaches the engine only when the script says
          -- it means one (Answer.unoffered), and then it must be outside: a script
          -- out of line with its prompt fails either way rather than passing on the
          -- engine's fallback.
          case (allowed, withinOffer prompt chosen, Answer.unoffered answer) of
            (False, _, _) -> failWith (Failure.MkUnexpectedActionChoice key verb (kind <> Text.pack ": the rule refuses it") [])
            (True, True, False) -> pure chosen
            (True, False, True) -> pure chosen
            (True, False, False) -> failWith (Failure.MkUnofferedAnswer key verb kind)
            (True, True, True) -> failWith (Failure.MkOfferedAnswer key verb kind)
        -- An answer the runner judges, as an interpreter does (legalAnswer), is
        -- one a refused Answer can carry; the prompt then takes the next entry.
        Entry.Refuse verb@(Move.Answer answer) -> do
          popAt key index
          chosen <- decodeAnswer verb answer
          allowed <- legalAnswer gs prompt chosen
          -- One the runner cannot judge goes to the engine, which must ask the same
          -- prompt again (CR 734.1), as a refused action must: answerPrompt checks
          -- the next prompt, and settle the end of the run.
          if allowed && withinOffer prompt chosen
            then chosen <$ State.modify' (\rehearsal -> rehearsal {refusing = Just (key, verb, kind)})
            else do
              found <- takeAnswer gs (Just (When.player key)) kind
              case found of
                Just (answerKey, next, nextTimed) -> answerGeneric gs answerKey kind next nextTimed prompt
                Nothing -> failWith (Failure.MkUnscheduledPrompt (When.depth key) (When.turn key) (When.phase key) (Just (When.player key)) kind [])
        entry -> failWith (Failure.MkUnexpectedPrompt key entry kind [])

-- | CR 201.4 / 201.4a: a chosen name must be a card's, and one the prompt's
-- restriction admits from the chooser's seat. Every other answer passes: the
-- engine judges those itself, or trusts them.
legalAnswer :: GameState.GameState -> Prompt.Type.Prompt r -> r -> Run Bool
legalAnswer gs prompt chosen = case prompt of
  Prompt.Type.ChooseCardName _ chooser _ restriction _ -> fmap (Interpreter.admitsName gs chooser restriction . snd) (referenced chosen)
  _ -> pure True

-- | Whether an answer names only what its prompt offers, for a prompt that
-- offers a list, and stays within its bounds, for one that offers a range. A
-- refused answer naming more is refused already; a taken one must carry
-- Answer.unoffered to reach the engine, which reads it with its own fallback.
--
-- Total over the prompts, so a new one is an arm here. An arm answering True
-- outright is a prompt whose every answer is on offer, or whose answer the
-- engine judges whole; the groups below say which.
withinOffer :: Prompt.Type.Prompt r -> r -> Bool
withinOffer prompt chosen = case prompt of
  Prompt.Type.RandomCard names -> Foldable.elem chosen names
  Prompt.Type.ChooseConjuredCard _ _ names -> Foldable.elem chosen names
  Prompt.Type.RandomPlayer players -> Foldable.elem chosen players
  Prompt.Type.RandomTarget targets -> Foldable.elem chosen targets
  Prompt.Type.RandomClause clauses -> Foldable.elem chosen clauses
  Prompt.Type.ChooseOpponent _ _ _ _ players -> Foldable.elem chosen players
  Prompt.Type.ChoosePlayer _ _ _ players -> Foldable.elem chosen players
  Prompt.Type.ChooseProliferate _ _ objects players ->
    Foldable.all (\y -> Foldable.elem y objects) (fst chosen) && Foldable.all (\y -> Foldable.elem y players) (snd chosen)
  Prompt.Type.ChooseCardInGraveyard _ _ _ cards _ -> Foldable.elem chosen cards
  Prompt.Type.ChooseCardFromAmong _ _ _ cards -> Foldable.elem chosen cards
  Prompt.Type.Search _ _ cards _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.Type.CastWhileSearching _ _ offers -> Foldable.all (\y -> Foldable.elem y offers) chosen
  Prompt.Type.ChooseTimeTravel _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) (Map.keys chosen)
  Prompt.Type.ChooseSacrifices _ _ _ objects _ _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseOfferedCastSpell _ _ offers -> Foldable.elem chosen offers
  Prompt.Type.RollDie sides -> 1 <= chosen && chosen <= sides
  Prompt.Type.RandomNumber low high -> low <= chosen && chosen <= high
  Prompt.Type.ChooseMixedCounterRemoval _ _ _ _ _ bearers -> Map.isSubmapOfBy (Map.isSubmapOfBy (<=)) chosen bearers
  Prompt.Type.ChoosePlayerCounterRemoval _ _ _ _ _ bearers -> Map.isSubmapOfBy (Map.isSubmapOfBy (<=)) chosen bearers
  Prompt.Type.ChooseWordSwap _ _ _ _ families newWord -> Engine.TextWord.swappable families newWord chosen
  Prompt.Type.RandomFirstPlayer players -> Foldable.elem chosen players
  Prompt.Type.RandomObject objects -> Foldable.elem chosen objects
  Prompt.Type.RandomStickerSheet slots -> Foldable.elem chosen slots
  Prompt.Type.ChooseDieResult _ _ _ _ results -> toInteger chosen < toInteger (Foldable.length results)
  Prompt.Type.ChooseCoinResult _ _ faces _ _ -> Foldable.elem chosen faces
  Prompt.Type.ChooseDiscard _ _ cards _ _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.Type.ChooseScry _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) (uncurry (<>) chosen)
  Prompt.Type.ChooseSurveil _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) (uncurry (<>) chosen)
  Prompt.Type.ChooseFateseal _ _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) (uncurry (<>) chosen)
  Prompt.Type.ChooseDefender _ _ players -> Foldable.elem chosen players
  Prompt.Type.ChooseRingBearer _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChooseBolster _ _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChooseAmass _ _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChooseBlight _ _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChooseBehold _ _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChooseVote _ _ _ choices abstain -> maybe abstain (\y -> Foldable.elem y choices) chosen
  Prompt.Type.ChooseCounterKind _ _ for kinds -> case for of
    CounterKindFor.AnotherOnPlayer _ -> Foldable.elem chosen kinds
    CounterKindFor.MovedBetween _ _ -> Foldable.elem chosen kinds
    CounterKindFor.EnteringWith _ -> Foldable.elem chosen kinds
    CounterKindFor.AnotherOn _ -> Foldable.elem chosen kinds
    CounterKindFor.PlacedOn _ -> Foldable.elem chosen kinds
    CounterKindFor.CopiedBy _ -> Foldable.elem chosen kinds
  Prompt.Type.ChooseCounterOrNone _ _ _ _ kinds -> Foldable.all (\y -> Foldable.elem y kinds) chosen
  Prompt.Type.ChooseDamageSource _ _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChooseCardInHand _ _ _ cards -> Foldable.elem chosen cards
  Prompt.Type.ChooseAnyNumber _ _ _ _ objects _ _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseDungeon _ _ dungeons -> Foldable.elem chosen dungeons
  Prompt.Type.ChooseSticker _ _ _ offered -> Foldable.elem chosen offered
  Prompt.Type.ChooseStickerOrNone _ _ _ offered -> Foldable.all (\y -> Foldable.elem y offered) chosen
  Prompt.Type.ChooseNamePosition _ _ _ positions -> Foldable.elem chosen positions
  Prompt.Type.ChooseTurnMarker _ _ markers -> Foldable.elem chosen markers
  Prompt.Type.ChooseCompanion _ _ companions -> Foldable.all (\y -> Foldable.elem y companions) chosen
  Prompt.Type.ChooseRoom _ _ _ rooms -> Foldable.elem chosen rooms
  Prompt.Type.ChooseHalf _ _ _ names -> Foldable.elem chosen names
  Prompt.Type.ChooseWord _ _ _ offered -> Foldable.elem chosen offered
  Prompt.Type.ChooseLegend _ _ objects _ -> Foldable.elem chosen objects
  Prompt.Type.ChooseAttackTarget _ _ _ targets -> Foldable.elem chosen targets
  Prompt.Type.ChooseEnlist _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseEncode _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseRerolledDie _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseSearchZones _ _ places -> Foldable.all (\y -> Set.member y places) chosen
  Prompt.Type.ChooseX _ _ _ _ least greatest -> case chosen of
    XDecision.Announces x -> least <= x && Foldable.all (x <=) greatest
    XDecision.Withdraws -> True
  Prompt.Type.ChooseLearn _ _ _ modes -> Foldable.all (\y -> Foldable.elem y modes) chosen
  Prompt.Type.ChooseSplice _ _ _ offers -> Foldable.all (\y -> Foldable.elem y (fmap fst offers)) chosen
  Prompt.Type.ChooseAssistant _ _ _ players -> Foldable.all (\y -> Foldable.elem y players) chosen
  Prompt.Type.ChooseRevealOnEntry _ _ _ cards -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.Type.ChooseManaType _ _ _ types -> Foldable.elem chosen types
  Prompt.Type.ChooseCardType _ _ _ types -> Foldable.elem chosen types
  Prompt.Type.ChooseColor _ _ _ colors -> Foldable.elem chosen colors
  Prompt.Type.ChooseDesignation _ _ _ sectors -> Foldable.elem chosen sectors
  Prompt.Type.ChooseProtector _ _ _ players _ -> Foldable.elem chosen players
  Prompt.Type.ChooseActivePlayer _ _ players -> Foldable.elem chosen players
  Prompt.Type.ChooseExilesFromGraveyard _ _ _ cards _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.Type.ChooseMaterials _ _ _ objects _ _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseExilesTotalling _ _ _ _ cards _ _ _ -> Foldable.all (\y -> Foldable.elem y (fmap fst cards)) chosen
  Prompt.Type.ChoosePermanent _ _ _ objects _ _ -> Foldable.elem chosen objects
  Prompt.Type.ChooseForTotalPower _ _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y (fmap fst objects)) chosen
  Prompt.Type.ChooseTaps _ _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseReturns _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseExiles _ _ _ objects _ -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseCounterRemoval _ _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChooseCounterRemovalAmong _ _ _ _ bearers -> Map.isSubmapOfBy (<=) chosen bearers
  Prompt.Type.ChooseCounterRemovalAtLeast _ _ _ _ bearers -> Map.isSubmapOfBy (<=) chosen bearers
  Prompt.Type.ChooseCounterRemovalUpTo _ _ _ _ bearers -> Map.isSubmapOfBy (<=) chosen bearers
  Prompt.Type.ChooseDistribution _ _ _ fewest total candidates -> Resolve.Common.distributes fewest total candidates chosen
  Prompt.Type.ChooseDivision _ _ _ dividing targets -> Target.divides dividing targets chosen
  Prompt.Type.ChooseAttachment _ _ _ objects -> Foldable.elem chosen objects
  Prompt.Type.ChoosePlayPermission _ _ _ permissions -> Foldable.elem chosen permissions
  Prompt.Type.ChooseHeldPermission _ _ _ permissions -> Foldable.elem chosen permissions
  Prompt.Type.ChooseClause _ _ _ _ _ clauses neither _ -> maybe neither (\y -> Foldable.elem y clauses) chosen
  Prompt.Type.ChooseModes _ _ _ modes _ -> Foldable.all (\y -> Set.member y modes) chosen
  Prompt.Type.ChooseManaToSpend _ _ units -> Foldable.elem chosen units
  Prompt.Type.ChooseManaSpentOnX _ _ _ shares -> Foldable.elem chosen shares
  Prompt.Type.AnnouncePhyrexianPayment _ _ _ _ payments -> Foldable.elem chosen payments
  Prompt.Type.AnnounceHybridPayment _ _ _ _ payments -> Foldable.elem chosen payments
  Prompt.Type.AnnounceHybridHalf _ _ _ _ types -> Foldable.elem chosen types
  Prompt.Type.ChooseHybridHalf _ _ _ _ symbols -> Foldable.elem chosen symbols
  Prompt.Type.ChooseReducedCost _ _ _ costs -> Foldable.elem chosen costs
  Prompt.Type.Bottom _ _ cards _ -> Foldable.all (\y -> Foldable.elem y cards) chosen
  Prompt.Type.MulliganAction _ _ actions -> Foldable.all (\y -> Foldable.elem y actions) chosen
  Prompt.Type.OpeningHandAction _ _ actions -> Foldable.all (\y -> Foldable.elem y actions) chosen
  Prompt.Type.ChooseCost _ _ _ costs _ _ -> Foldable.elem chosen costs
  Prompt.Type.ChooseManaSource _ _ _ candidates _ -> Foldable.all (\y -> Foldable.elem y candidates) chosen
  Prompt.Type.ChooseExtraManaSource _ _ candidates -> Foldable.all (\y -> Foldable.elem y candidates) chosen
  Prompt.Type.ChooseCopyTarget _ _ _ objects -> Foldable.all (\y -> Foldable.elem y objects) chosen
  Prompt.Type.ChooseManaYield _ _ _ options -> Foldable.elem chosen options
  Prompt.Type.ChooseLoopMembers _ _ _ howMany members -> Foldable.all (\y -> Foldable.elem y members) chosen && (howMany /= LoopMembers.One || Foldable.length chosen == 1)
  Prompt.Type.ChoosePile _ _ _ piles _ -> Foldable.elem chosen piles
  Prompt.Type.ChooseFromOutsideTheGame _ _ cards least most -> Foldable.all (\y -> Foldable.elem y (fmap fst cards)) chosen && least <= List.genericLength chosen && List.genericLength chosen <= most
  Prompt.Type.DeclareAttackers _ _ attackers -> Foldable.all (\y -> Foldable.elem y attackers) chosen
  Prompt.Type.DeclareBands _ _ attackers -> Foldable.all (Foldable.all (\y -> Foldable.elem y (fmap fst attackers))) chosen
  Prompt.Type.DividePiles _ _ creatures _ -> Foldable.all (Foldable.all (\y -> Foldable.elem y creatures)) chosen
  Prompt.Type.DeclareBlockers _ _ blockers attackers -> Foldable.all (\y -> Foldable.elem y (fmap fst blockers)) (Map.keys chosen) && Foldable.all (Foldable.all (\y -> Foldable.elem y attackers)) chosen
  Prompt.Type.ChooseTargets _ _ _ offered -> Map.isSubmapOfBy (\picked (_, legal) -> Set.isSubsetOf picked legal) chosen offered
  Prompt.Type.AnnounceTargets _ _ _ offered -> Foldable.all (\y -> Map.member y offered) (Map.keys chosen)
  Prompt.Type.AssignCombatDamage _ _ _ offered _ _ power -> Damage.wellFormedAssignment offered power chosen
  Prompt.Type.ChooseRedistribution _ _ totals -> Foldable.all (\y -> Foldable.elem y (fmap fst totals)) (Map.keys chosen <> Map.elems chosen)
  Prompt.Type.ChooseDistributedMovedCounters _ _ _ _ _ candidates -> Foldable.all (\y -> Foldable.elem y candidates) (Map.keys chosen)
  Prompt.Type.ChooseMovedCounters _ _ _ _ available -> Map.isSubmapOfBy (<=) chosen available
  Prompt.Type.ChooseMovedCountersAtLeastOne _ _ _ _ available -> Map.isSubmapOfBy (<=) chosen available
  Prompt.Type.ChooseStoredRerolls _ _ _ stored -> Map.isSubmapOfBy (<=) chosen stored
  -- Indices into the results offered.
  Prompt.Type.RerollDice _ _ results _ -> Foldable.all (< List.genericLength (NonEmpty.toList results)) chosen
  -- An index into the list offered.
  Prompt.Type.ChooseReplacement _ _ entries -> indexInto entries chosen
  Prompt.Type.ChooseEntryOption _ _ _ options -> indexInto options chosen
  Prompt.Type.ChooseDelayedTriggerEvent _ _ _ events -> indexInto (NonEmpty.toList events) chosen
  Prompt.Type.ChooseRollModifier _ _ modifiers -> indexInto (NonEmpty.toList modifiers) chosen
  -- A permutation of the indices of what is ordered (Parun.Engine.Game.permute).
  Prompt.Type.OrderTriggers _ _ entries -> permutationOf entries chosen
  Prompt.Type.OrderTimestamps _ _ objects -> permutationOf objects chosen
  Prompt.Type.OrderManaActivations _ _ objects -> permutationOf objects chosen
  Prompt.Type.OrderEntries _ _ objects -> permutationOf objects chosen
  Prompt.Type.OrderComponentCards _ _ _ printings -> permutationOf printings chosen
  Prompt.Type.ChooseStickerKeeper _ _ printings -> chosen < Natural.length printings
  Prompt.Type.ChooseTokenKind _ _ _ kinds -> chosen < Natural.length kinds
  Prompt.Type.KeepHand _ _ hands -> chosen < Natural.length hands
  Prompt.Type.OrderCostComponents _ _ components -> permutationOf components chosen
  Prompt.Type.OrderForEach _ _ _ recipients -> permutationOf recipients chosen
  Prompt.Type.ArrangeLibraryCards _ _ objects -> permutationOf objects chosen
  Prompt.Type.ArrangeLibraryArrivals _ _ _ objects -> permutationOf objects chosen
  Prompt.Type.Shuffle objects -> List.sort chosen == List.sort objects
  -- A number up to a bound.
  Prompt.Type.ChooseAssistAmount _ _ _ most -> chosen <= most
  Prompt.Type.ChoosePaidEnergy _ _ _ most -> chosen <= most
  Prompt.Type.ChooseNumber _ _ _ least _ most except -> least <= chosen && Foldable.all (chosen <=) most && Set.notMember chosen except
  -- Every value of the answer's type is on offer: a yes or no, a coin face, a
  -- side, an end of the library, a decision whose every arm the prompt allows.
  Prompt.Type.CallCoin {} -> True
  Prompt.Type.ChooseGuess {} -> True
  Prompt.Type.FlipCoin -> True
  Prompt.Type.Concede {} -> True
  Prompt.Type.ChooseBuyback {} -> True
  Prompt.Type.ChooseEntwine {} -> True
  Prompt.Type.ChooseKicker {} -> True
  Prompt.Type.ChooseExert {} -> True
  Prompt.Type.ChooseExplore {} -> True
  Prompt.Type.ChooseDredge {} -> True
  Prompt.Type.ChooseLandOrNonland {} -> True
  Prompt.Type.ChooseRiot {} -> True
  Prompt.Type.ChooseUnleash {} -> True
  Prompt.Type.ChooseTribute {} -> True
  Prompt.Type.ChooseRepeat {} -> True
  Prompt.Type.ChoosePreventionRider {} -> True
  Prompt.Type.ChoosePrevention {} -> True
  Prompt.Type.ChooseRedirect {} -> True
  Prompt.Type.ChooseCombatDamageOption {} -> True
  Prompt.Type.ChooseSubstitute {} -> True
  Prompt.Type.ChoosePayLifeOnEntry {} -> True
  Prompt.Type.ChoosePutExiledOnEntry {} -> True
  Prompt.Type.ChooseTurnUpAttachment {} -> True
  Prompt.Type.ChooseCommandZoneOfferFirst {} -> True
  Prompt.Type.ChooseOptional {} -> True
  Prompt.Type.ChooseToPay {} -> True
  Prompt.Type.ChooseForage {} -> True
  Prompt.Type.ChooseParity {} -> True
  Prompt.Type.ChooseMutateSide {} -> True
  Prompt.Type.ChooseLibraryEnd {} -> True
  Prompt.Type.OfferedCast {} -> True
  Prompt.Type.OfferedTokenCopy {} -> True
  Prompt.Type.OfferedMiracleReveal {} -> True
  Prompt.Type.OfferedExtra {} -> True
  Prompt.Type.Rethrow {} -> True
  Prompt.Type.ReverseManaAbilities {} -> True
  Prompt.Type.PayLifeForMana {} -> True
  Prompt.Type.ReturnCommander {} -> True
  Prompt.Type.DeclareMulligan {} -> True
  -- A subtype of the prompt's family (CR 205.3), of its list where it has one.
  Prompt.Type.ChooseSubtype _ _ _ family among -> Engine.Subtype.offered family among chosen
  -- Any card name, an open class the prompt does not list (legalAnswer's
  -- question).
  Prompt.Type.ChooseCardName {} -> True
  -- A distribution or an adjustment rather than a pick from a list, judged
  -- whole by the engine.
  Prompt.Type.AllocateDamage {} -> True
  Prompt.Type.AdjustDieRoll {} -> True
  Prompt.Type.ArrangeGraveyardCards {} -> True
  Prompt.Type.ChooseClash {} -> True
  Prompt.Type.ChooseReadAheadChapter {} -> True
  -- Never answered by an Answer: a move answers ChooseAction, and the rest are
  -- the engine's own lookups and its randomness.
  Prompt.Type.ChooseAction {} -> True
  Prompt.Type.LookUpCard {} -> True
  Prompt.Type.ReferenceCards {} -> True
  Prompt.Type.ReferenceNames {} -> True

-- Whether an index answer points into the list offered.
indexInto :: [a] -> Natural.Type.Natural -> Bool
indexInto offered i = toInteger i < toInteger (Foldable.length offered)

-- Whether an ordering answer is a permutation of the offered list's indices.
permutationOf :: [a] -> [Natural.Type.Natural] -> Bool
permutationOf offered order = List.sort order == zipWith const [0 ..] offered

-- | A priority prompt: first the checks at the head of this moment, in timeline
-- order, then the first move that takes priority, and a pass when there is
-- none. An entry for a prompt the engine elided stays queued rather than
-- blocking the move behind it, and is reported as unreached.
answerActionPrompt :: GameState.GameState -> PlayerId.PlayerId -> [Action.Action] -> Prompt.Type.Prompt Action.Action -> Run Action.Action
answerActionPrompt gs pid actions prompt = do
  made gs
  key <- whenOf gs pid
  runLeadingChecks key gs
  entries <- queueAt key
  let takesPriority timed = case Timed.entry timed of
        Entry.Do Move.Cast {} -> True
        Entry.Do Move.PlayLand {} -> True
        Entry.Do Move.Activate {} -> True
        Entry.Do Move.Pass -> True
        Entry.Refuse Move.Cast {} -> True
        Entry.Refuse Move.PlayLand {} -> True
        Entry.Refuse Move.Activate {} -> True
        Entry.Do Move.Take {} -> True
        Entry.Refuse Move.Take {} -> True
        -- A recording's answer, by the action's place in the offer.
        Entry.Do (Move.Answer answer) -> Answer.prompt answer == Text.pack "ChooseAction"
        _ -> False
  case Foldable.find (takesPriority . snd) (zip [0 ..] (Foldable.toList entries)) of
    Nothing -> pure Action.Pass
    Just (index, timed) -> case (Timed.source timed, Timed.entry timed) of
      (Just ref, _) -> failWith (Failure.MkUnexpectedQualifier key (Text.pack "ChooseAction") ref)
      (Nothing, Entry.Do Move.Pass) -> do
        popAt key index
        pure Action.Pass
      (Nothing, Entry.Do (Move.Answer _)) -> answerGeneric gs key (Text.pack "ChooseAction") index timed prompt
      (Nothing, Entry.Do verb) -> do
        offered <- actionLines gs actions
        matching <- actionsMatching gs verb actions
        chosen <- case matching of
          [] -> failWith (Failure.MkActionNotOffered key verb offered)
          [action] -> pure action
          _ -> failWith (Failure.MkAmbiguousAction key verb offered)
        popAt key index
        State.modify' (\rehearsal -> rehearsal {pending = Just (key, verb, choicesOf verb), awaiting = Map.insert (When.depth key) (key, verb, gs) (awaiting rehearsal)})
        pure chosen
      -- A refused move the engine does not offer is refused already; one it
      -- does offer is taken, and must be reversed (CR 734.1).
      (Nothing, Entry.Refuse verb) -> do
        offered <- actionLines gs actions
        matching <- actionsMatching gs verb actions
        popAt key index
        case matching of
          [] -> answerActionPrompt gs pid actions prompt
          [action] -> do
            State.modify' (\rehearsal -> rehearsal {pending = Just (key, verb, choicesOf verb), reversing = Just (key, verb, pid, gs)})
            pure action
          _ -> failWith (Failure.MkAmbiguousAction key verb offered)
      (Nothing, Entry.Expect _) -> pure Action.Pass

-- | A move taken at priority must have happened by the next priority prompt: an
-- action the engine reverses (CR 734.1) leaves the state as the move found it,
-- and its player is asked again (CR 734.2). A cast is asked whether it became
-- cast (CR 601.2i) instead: a reversed cast can still leave its card turned up
-- (CR 406.3a) and the mana abilities its payer chose to keep (CR 734.1).
--
-- The log between the two prompts must also account for the board they leave
-- (Parun.Engine.Ledger), whatever was taken.
made :: GameState.GameState -> Run ()
made gs = do
  nesting <- State.gets depth
  previous <- State.gets (Map.lookup nesting . awaiting)
  earlier <- State.gets (Map.lookup nesting . audited)
  State.modify' (\rehearsal -> rehearsal {awaiting = Map.delete nesting (awaiting rehearsal), audited = Map.insert nesting gs (audited rehearsal)})
  case previous of
    Just (key, verb, before) | not (happened verb before gs) -> failWith (Failure.MkUnmadeMove key verb)
    _ -> pure ()
  case NonEmpty.nonEmpty (foldMap (\x -> Ledger.discrepancies x gs) earlier) of
    Just found -> failWith (Failure.MkUnloggedChanges nesting (TurnRegisters.turnNumber (GameState.turn gs)) (TurnRegisters.phase (GameState.turn gs)) found)
    Nothing -> pure ()

-- | Whether a move taken on one state shows in another.
happened :: Move.Move -> GameState.GameState -> GameState.GameState -> Bool
happened verb before after = case verb of
  Move.Cast {} ->
    let cast logged = case LoggedEvent.event logged of
          GameEvent.SpellCast {} -> True
          _ -> False
     in Foldable.any cast (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn before))) (TurnRegisters.events (GameState.turn after)))
  _ -> not (untouched before after)

-- | Whether a state is the one a move was taken on, but for the bookkeeping
-- written whatever the move did: who has passed and holds priority (CR
-- 117.3c), CR 104.4b's loop tallies, the counters that allocate
-- event groups, timestamps and object ids, which a reversal need not rewind,
-- the board the last control sample read, retaken at every check, and CR
-- 734.1's note of why a reversal happened (Bookkeeping.undone).
untouched :: GameState.GameState -> GameState.GameState -> Bool
untouched before after =
  let quiet gs =
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.passed = Set.empty,
                  TurnRegisters.priority = Nothing
                },
            GameState.bookkeeping =
              (GameState.bookkeeping gs)
                { Bookkeeping.sinceQuestion = Bookkeeping.sinceQuestion (GameState.bookkeeping before),
                  Bookkeeping.sinceChoice = Bookkeeping.sinceChoice (GameState.bookkeeping before),
                  Bookkeeping.nextEventGroup = Bookkeeping.nextEventGroup (GameState.bookkeeping before),
                  Bookkeeping.nextTimestamp = Bookkeeping.nextTimestamp (GameState.bookkeeping before),
                  Bookkeeping.nextObjectId = Bookkeeping.nextObjectId (GameState.bookkeeping before),
                  Bookkeeping.undone = Bookkeeping.undone (GameState.bookkeeping before)
                },
            GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAtControlSample = Snapshots.boardAtControlSample (GameState.snapshots before)}
          }
   in quiet before == quiet after

-- | The checks at the head of a moment's queue, evaluated and taken in order,
-- stopping at the first move or Prompt view, which waits for a prompt other
-- than priority.
runLeadingChecks :: When.When -> GameState.GameState -> Run ()
runLeadingChecks key gs = takeLeadingChecks (const (not . readsPrompt)) key gs Nothing False

-- | At a prompt other than priority, the Prompt views at the head of the
-- decider's queue (the active player's, for a prompt nobody decides), read
-- against it, and a Witnessed, ChosenNumbers or Zone view behind one: what the
-- seat was shown before deciding (Liar's Pendulum's announced guess, Menacing
-- Ogre's earlier numbers, the card Kroxa has yet to discard). Every other check waits for priority.
runPromptChecks :: GameState.GameState -> Maybe Label.Label -> Prompt.Type.Prompt r -> Run ()
runPromptChecks gs decider prompt = do
  key <- deciderKey gs decider
  takeLeadingChecks (\behind check -> readsPrompt check || (behind && Foldable.any (\view -> readsView view check) [View.Witnessed, View.ChosenNumbers, View.Zone])) key gs (Just (MkAskedPrompt prompt)) False

readsPrompt :: Check.Check -> Bool
readsPrompt = readsView View.Prompt

readsView :: View.View -> Check.Check -> Bool
readsView view check = case check of
  Check.View viewIs -> ViewIs.view viewIs == view
  _ -> False

-- | The checks at the head of `key`'s queue that `taken` admits, told whether a
-- Prompt view was taken ahead of each.
takeLeadingChecks :: (Bool -> Check.Check -> Bool) -> When.When -> GameState.GameState -> Maybe AskedPrompt -> Bool -> Run ()
takeLeadingChecks taken key gs asked behind = do
  entries <- queueAt key
  case Seq.lookup 0 entries of
    Just timed
      | Entry.Expect check <- Timed.entry timed,
        taken behind check -> case Timed.source timed of
          Just ref -> failWith (Failure.MkUnexpectedQualifier key (Text.pack "check") ref)
          Nothing -> do
            expect (Just key) gs asked check
            popAt key 0
            takeLeadingChecks taken key gs asked (behind || readsPrompt check)
    _ -> pure ()

-- | The prompt a check runs at, for a Prompt view to read.
data AskedPrompt where
  MkAskedPrompt :: Prompt.Type.Prompt r -> AskedPrompt

choicesOf :: Move.Move -> Choices.Choices
choicesOf verb = case verb of
  Move.Cast casting -> Casting.choices casting
  Move.Activate activation -> Activation.choices activation
  Move.Take taking -> Taking.choices taking
  _ -> Choices.none

actionsMatching :: GameState.GameState -> Move.Move -> [Action.Action] -> Run [Action.Action]
actionsMatching gs verb actions = case verb of
  Move.Cast casting -> do
    oid <- resolveObject (Casting.object casting) gs
    let facingMatches facing = Foldable.all (== Facing.isFaceDown facing) (Casting.faceDown casting)
        faceMatches name = Foldable.all (== name) (Casting.face casting)
    pure (filter (\action -> case action of Action.Cast candidate name facing -> candidate == oid && faceMatches name && facingMatches facing; _ -> False) actions)
  Move.PlayLand ref -> do
    oid <- resolveObject ref gs
    pure (filter (\action -> case action of Action.Play candidate _ -> candidate == oid; _ -> False) actions)
  Move.Activate activation -> do
    oid <- resolveObject (Activation.object activation) gs
    let selected = fmap (\index -> List.genericDrop index (Projection.abilitiesOf oid gs)) (Activation.ability activation)
    pure (filter (matchesActivation oid selected) actions)
  Move.Take taking -> fmap (fmap fst . filter ((== Taking.action taking) . snd) . zip actions) (actionLines gs actions)
  _ -> pure []

matchesActivation :: ObjectId.ObjectId -> Maybe [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Action.Action -> Bool
matchesActivation oid selected action = case action of
  Action.Activate candidate ability -> candidate == oid && maybe True ((== Just ability) . Maybe.listToMaybe) selected
  _ -> False

answerActionChoice :: When.When -> Move.Move -> Choices.Choices -> Asked.Asked GameState.GameState r -> Run r
answerActionChoice key verb choices asked =
  let prompt = Asked.prompt asked
      gs = Asked.game asked
      kind = Prompt.kindOf prompt
      unexpected :: Run b
      unexpected = failWith (Failure.MkUnexpectedActionChoice key verb kind [])
   in case prompt of
        -- Slot by slot: this prompt takes the slots it offers, every one named.
        Prompt.Type.ChooseTargets _ _ _ offered
          | not (Map.null (Choices.targetsBySlot choices)) -> do
              let mine = Map.restrictKeys (Choices.targetsBySlot choices) (Map.keysSet offered)
              Monad.unless (Map.size mine == Map.size offered) unexpected
              chosen <- resolveSlots gs key verb offered mine
              updateChoices (\current -> current {Choices.targetsBySlot = Map.withoutKeys (Choices.targetsBySlot current) (Map.keysSet offered)})
              pure chosen
        Prompt.Type.AnnounceTargets _ _ _ offered
          | not (Map.null (Choices.targetsBySlot choices)) -> do
              let mine = Map.restrictKeys (Choices.targetsBySlot choices) (Map.keysSet offered)
              Monad.unless (Map.size mine == Map.size offered) unexpected
              counts <- announceSlots key verb offered mine
              forced <- forcedAnnouncement gs key verb offered (Choices.targetsBySlot choices) counts
              -- A slot announced at zero raises no ChooseTargets to spend it,
              -- nor does a forced announcement.
              let spent = if forced then Map.keysSet offered else Map.keysSet (Map.filter (== 0) counts)
              updateChoices (\current -> current {Choices.targetsBySlot = Map.withoutKeys (Choices.targetsBySlot current) spent})
              pure counts
        Prompt.Type.ChooseTargets _ _ _ offered -> case (Choices.targets choices, Map.toList offered) of
          (Just targets, [(slot, (count, candidates))]) -> do
            undoing <- State.gets reversing
            -- A refused move's illegal target, or its count where the slot's
            -- count left nothing to announce (Comet Storm's), goes to the
            -- engine, whose CR 601.2e check is what reverses it.
            let undone = Maybe.isJust undoing
                unoffered ref = if undone then fmap (either Recipient.ToPlayer Recipient.ToObject) (resolveEither ref gs) else unexpected
            if Natural.length targets /= count && not undone
              then unexpected
              else do
                resolved <- traverse (\ref -> resolveRecipient gs ref candidates (unoffered ref)) targets
                let selected = Set.fromList resolved
                if Natural.length selected == Natural.length targets && (undone || Natural.length selected == count)
                  then do
                    updateChoices (\current -> current {Choices.targets = Nothing})
                    pure (Map.singleton slot selected)
                  else unexpected
          _ -> unexpected
        -- CR 601.2c: a single variable slot announces as many targets as the
        -- move names, and the list stays for the ChooseTargets that follows;
        -- none follows an announced zero, nor one announcing every candidate
        -- (forcedAnnouncement), so such a list is spent here.
        Prompt.Type.AnnounceTargets _ _ _ offered -> case (Choices.targets choices, Map.toList offered) of
          (Just targets, [(slot, (range, candidates))])
            | TargetCount.least range <= Natural.length targets
                && Natural.length targets <= TargetCount.ceilingOn (Natural.length candidates) range -> do
                let counts = Map.singleton slot (Natural.length targets)
                forced <- forcedAnnouncement gs key verb offered (Map.singleton slot (Seq.fromList targets)) counts
                Monad.when forced (updateChoices (\current -> current {Choices.targets = Nothing}))
                pure counts
          _ -> unexpected
        Prompt.Type.ChooseModes _ _ _ legal selection -> do
          undoing <- State.gets reversing
          case Choices.modes choices of
            Just modes
              -- A refused move's unsatisfying modes go to the engine, whose
              -- CR 601.2b gate (Modal.selectionSatisfiedBy) reverses it.
              | Modal.selectionSatisfiedBy legal selection modes || Maybe.isJust undoing -> do
                  updateChoices (\current -> current {Choices.modes = Nothing})
                  pure modes
            _ -> unexpected
        Prompt.Type.ChooseX _ _ _ _ minimumX maximumX -> do
          undoing <- State.gets reversing
          case Choices.x choices of
            Just x
              -- A refused move's out-of-range X goes to the engine, whose
              -- CR 101.1 gate and CR 601.2 reversal are what reverse it.
              | (minimumX <= x && Foldable.all (x <=) maximumX) || Maybe.isJust undoing -> do
                  updateChoices (\current -> current {Choices.x = Nothing})
                  pure (XDecision.Announces x)
            _ -> unexpected
        -- Candidates sharing their mana and their offer (an activation cost's
        -- choice, CR 602.2b) are told apart only by index: a move naming
        -- neither takes the Answer its key schedules.
        Prompt.Type.ChooseCost {}
          | Maybe.isNothing (Choices.cost choices) && Maybe.isNothing (Choices.costOffer choices) -> do
              found <- takeAnswer gs (Just (When.player key)) kind
              case found of
                Just (answerKey, index, timed) -> answerGeneric gs answerKey kind index timed prompt
                Nothing -> unexpected
        Prompt.Type.ChooseCost _ _ _ candidates _ _ -> case filter (namedCandidate choices) candidates of
          [cost]
            | Maybe.isJust (Choices.cost choices) || Maybe.isJust (Choices.costOffer choices) -> do
                updateChoices (\current -> current {Choices.cost = Nothing, Choices.costOffer = Nothing})
                pure cost
          _ -> unexpected
        -- A PERMUTATION is the only legal answer, so the order is checked
        -- against the printed indices rather than trusted: one naming an index
        -- twice would pay one component twice and skip another.
        Prompt.Type.OrderCostComponents _ _ components -> case Choices.costOrder choices of
          Just order
            | List.sort order == fmap fst (zip [0 ..] components) -> do
                updateChoices (\current -> current {Choices.costOrder = Nothing})
                pure order
          _ -> unexpected
        Prompt.Type.ChooseManaSource _ _ _ candidates _ -> answerManaSource gs key verb choices kind candidates
        Prompt.Type.ChooseExtraManaSource _ _ candidates -> answerManaSource gs key verb choices kind candidates
        -- A miss names every yield offered, whole units and all: a unit's
        -- production tags (an artifact's Artifact) are easy to leave out.
        Prompt.Type.ChooseManaYield _ _ _ candidates ->
          let offeredYields = fmap (Mana.Type.MkMana . Production.yieldUnits) (NonEmpty.toList candidates)
              unmatched = failWith (Failure.MkUnexpectedActionChoice key verb kind (fmap (Common.render . Codec.encode Codec.Mana.codec) offeredYields))
           in case Seq.viewl (Choices.manaYields choices) of
                Seq.EmptyL -> unmatched
                -- Recipient-blind: the yield is matched on its units alone.
                wanted :< rest -> case filter ((== Mana.Type.unwrap wanted) . Production.yieldUnits) (NonEmpty.toList candidates) of
                  [option] -> do
                    updateChoices (\current -> current {Choices.manaYields = rest})
                    pure option
                  _ -> unmatched
        _ -> unexpected

-- | CR 601.2b: whether a candidate cost is the one a move's `cost` and
-- `costOffer` name, each read only where given.
namedCandidate :: Choices.Choices -> CandidateCost.CandidateCost -> Bool
namedCandidate choices candidate =
  let arming = Maybe.isJust (CandidateCost.arms candidate)
      offered offer = case (offer, CandidateCost.keyword candidate) of
        (CostOffer.ByKeyword designator, Just keyword) -> Keyword.designates designator keyword
        (CostOffer.ByNoKeyword, Nothing) -> not arming
        (CostOffer.Arming, _) -> arming
        _ -> False
   in Foldable.all ((== Cost.mana (CandidateCost.cost candidate)) . Just) (Choices.cost choices)
        && Foldable.all offered (Choices.costOffer choices)

-- | Whether the engine reversed a refused action (CR 734.1): its marks are gone,
-- and it changed nothing or the engine noted the reversal (Bookkeeping.undone).
-- The note is what tells a reversal keeping mana abilities from an action that
-- stood, Mystic Gate's kept {C} being a mana ability of its own.
reversed :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState -> Bool
reversed actor before after =
  unmoved actor before after
    && (Map.member actor (Bookkeeping.undone (GameState.bookkeeping after)) || untouched before after)

-- | Whether a refused action's marks are off the state: the acting player's hand
-- unchanged, nothing new on the stack but triggered abilities, and no permanent
-- added to the battlefield, whoever owns it (CR 108.3). A kept mana ability may
-- have triggered some, and its cost taken a permanent away (CR 734.1; the
-- scenario
-- leaves-trigger/cr-734-1-market-gnome-exiled-by-a-kept-food-chain-during-a-reversed-craft-still-triggers).
unmoved :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState -> Bool
unmoved actor before after =
  let stack = TurnRegisters.stack . GameState.turn
      (added, stood) = List.splitAt (Foldable.length (stack after) - Foldable.length (stack before)) (stack after)
      triggered oid = case fmap Object.source (Game.lookupObject oid after) of
        Just (Source.OfTrigger _) -> True
        _ -> False
   in stood == stack before
        && Foldable.all triggered added
        && Game.zoneMembers Zone.Hand actor before == Game.zoneMembers Zone.Hand actor after
        && Set.isSubsetOf (GameState.battlefield after) (GameState.battlefield before)

answerManaSource :: GameState.GameState -> When.When -> Move.Move -> Choices.Choices -> Text.Text -> NonEmpty.NonEmpty ObjectId.ObjectId -> Run (Maybe ObjectId.ObjectId)
answerManaSource gs key verb choices kind candidates = case Seq.viewl (Choices.manaSources choices) of
  Seq.EmptyL -> failWith (Failure.MkUnexpectedActionChoice key verb kind [])
  wanted :< rest -> do
    resolved <- traverse (resolveOffered gs key kind (NonEmpty.toList candidates)) wanted
    updateChoices (\current -> current {Choices.manaSources = rest})
    pure resolved

updateChoices :: (Choices.Choices -> Choices.Choices) -> Run ()
updateChoices f =
  State.modify' $ \rehearsal ->
    rehearsal {pending = fmap (\(key, verb, choices) -> (key, verb, f choices)) (pending rehearsal)}

-- | The require-match-pop sequence every non-priority prompt shares: nothing at
-- this moment is an unscheduled prompt, an entry with another verb an
-- unexpected one, and the pop happens once, before the arm resolves anything.
onEntry ::
  ([Text.Text] -> Run a) ->
  When.When ->
  Text.Text ->
  [Text.Text] ->
  Run (Maybe (Int, Timed.Timed)) ->
  (Move.Move -> Maybe (Run a)) ->
  Run a
onEntry unscheduled key kind offers select match = do
  found <- select
  case found of
    Nothing -> unscheduled offers
    Just (index, timed) -> case Timed.entry timed of
      Entry.Do verb
        | Just action <- match verb -> do
            popAt key index
            action
      Entry.Refuse verb
        | Just action <- match verb -> do
            popAt key index
            -- A refused move naming something the prompt did not offer is
            -- refused already: the prompt takes the next entry instead.
            State.StateT $ \before -> catchHalt (State.runStateT action before {refusing = Just (key, verb, kind)}) $ \stopped -> case stopped of
              Failed Failure.MkUnofferedObject {} -> State.runStateT (onEntry unscheduled key kind offers select match) before
              Failed Failure.MkActionNotOffered {} -> State.runStateT (onEntry unscheduled key kind offers select match) before
              _ -> MkHalted stopped
      entry -> failWith (Failure.MkUnexpectedPrompt key entry kind offers)

-- Checks -----------------------------------------------------------------------

-- | Fails the run unless the check holds on this state, naming the entries
-- still queued for an earlier step: the run stops here, so they never ran.
expect :: Maybe When.When -> GameState.GameState -> Maybe AskedPrompt -> Check.Check -> Run ()
expect key gs asked check = do
  observed <- observe gs asked check
  case observed of
    Nothing -> pure ()
    Just actual -> do
      remaining <- State.gets queues
      let step moment = (When.turn moment, When.phase moment)
          earlier moment = Foldable.any (\now -> When.depth moment == When.depth now && step moment < step now) key
          skipped = foldMap snd (filter (earlier . fst) (Map.toAscList remaining))
      failWith (Failure.MkCheckFailed key check actual skipped)

-- | Nothing when the check holds, else what was there instead.
observe :: GameState.GameState -> Maybe AskedPrompt -> Check.Check -> Run (Maybe Text.Text)
observe gs asked check = case check of
  Check.Life (LifeIs.MkLifeIs label life) -> do
    pid <- resolvePlayer label
    let actual = fmap Player.life (Map.lookup pid (GameState.players gs))
    pure (if actual == Just life then Nothing else Just (Text.pack (maybe "no such player" show actual)))
  Check.Count (CountIs.MkCountIs label zone card count) -> do
    pid <- resolvePlayer label
    let members = case zone of
          -- CR 110.2: on the battlefield, what a player has is what they
          -- control, and a permanent's name is its projected one.
          Zone.Battlefield -> filter (\oid -> Projection.controllerOf oid gs == Just pid) (Set.toList (GameState.battlefield gs))
          _ -> Game.zoneMembers zone pid gs
        namesOf oid = case zone of
          Zone.Battlefield -> Projection.namesOf oid gs
          _ -> Game.namesOf oid gs
        actual = Natural.length (filter (Set.member card . namesOf) members)
    pure (if actual == count then Nothing else Just (Text.pack (show actual)))
  Check.Damage (DamageIs.MkDamageIs ref damage) -> do
    oid <- resolveObject ref gs
    let actual = fmap Object.damage (Game.lookupObject oid gs)
    pure (if actual == Just damage then Nothing else Just (Text.pack (maybe "no such object" show actual)))
  Check.Tapped (TappedIs.MkTappedIs ref tapped) -> do
    oid <- resolveObject ref gs
    let actual = fmap Object.tapped (Game.lookupObject oid gs)
    pure (if actual == Just tapped then Nothing else Just (Text.pack (maybe "no such object" show actual)))
  Check.Counters (CountersAre.MkCountersAre ref kind count) -> do
    oid <- resolveObject ref gs
    let actual = fmap (Map.findWithDefault 0 kind . Object.counters) (Game.lookupObject oid gs)
    pure (if actual == Just count then Nothing else Just (Text.pack (maybe "no such object" show actual)))
  -- The projected types (CR 613.1d), never the printed card's.
  Check.Types (TypesAre.MkTypesAre ref types) -> do
    oid <- resolveObject ref gs
    let actual = Projection.cardTypesOf oid gs
    pure (if actual == types then Nothing else Just (Text.pack (show (Set.toList actual))))
  Check.Attackers (AttackersAre.MkAttackersAre expected) -> do
    wanted <- fmap Map.fromList (traverse (\(attacker, target) -> (,) <$> resolveObject attacker gs <*> resolveEither target gs) (Map.toList expected))
    let actual = Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs))
        targetOf target = case target of
          AttackTarget.OfPlayer pid -> Left pid
          AttackTarget.OfPlaneswalker oid -> Right oid
          AttackTarget.OfBattle oid -> Right oid
    if fmap targetOf actual == wanted
      then pure Nothing
      else do
        described <- traverse (\(attacker, target) -> (\a t -> a <> Text.pack " attacking " <> t) <$> describeObject gs attacker <*> describeTarget gs target) (Map.toList actual)
        pure (Just (if Foldable.null described then Text.pack "nothing attacking" else Text.intercalate (Text.pack ", ") described))
  Check.Blockers (BlockersAre.MkBlockersAre ref expected) -> do
    oid <- resolveObject ref gs
    wanted <- traverse (fmap Set.fromList . traverse (\x -> resolveObject x gs) . Set.toList) expected
    let actual = Map.lookup oid (Combat.Type.blockers (TurnRegisters.combat (GameState.turn gs)))
    if actual == wanted
      then pure Nothing
      else case actual of
        Nothing -> pure (Just (Text.pack "unblocked"))
        Just blockers -> fmap (\named -> Just (Text.pack "blocked by [" <> Text.intercalate (Text.pack ", ") named <> Text.pack "]")) (describeAll gs (Set.toList blockers))
  Check.Defenders (DefendersAre.MkDefendersAre expected) -> do
    actual <- traverse labelOf (Combat.Type.defenders (TurnRegisters.combat (GameState.turn gs)))
    pure (if actual == expected then Nothing else Just (Text.pack (show (fmap Label.unwrap actual))))
  Check.PlayerCounters (PlayerCountersAre.MkPlayerCountersAre label kind count) -> do
    pid <- resolvePlayer label
    let actual = fmap (Map.findWithDefault 0 kind . Player.counters) (Map.lookup pid (GameState.players gs))
    pure (if actual == Just count then Nothing else Just (Text.pack (maybe "no such player" show actual)))
  -- The projected subtypes (CR 613.1d), never the printed card's.
  Check.Subtypes (SubtypesAre.MkSubtypesAre ref subtypes) -> do
    oid <- resolveObject ref gs
    let actual = Projection.subtypesOf oid gs
    pure (if actual == subtypes then Nothing else Just (Text.pack (show (Set.toList actual))))
  -- The projected names (CR 707.2's copiable values), never the printed card's.
  Check.Names (NamesAre.MkNamesAre ref names) -> do
    oid <- resolveObject ref gs
    let actual = Projection.namesOf oid gs
    pure (if actual == names then Nothing else Just (Text.pack (show (fmap CardName.unwrap (Set.toList actual)))))
  -- A rendered view, compared as JSON; objects named as the runner's
  -- messages name them.
  Check.View viewIs -> do
    actual <- renderView gs asked viewIs
    pure (if actual == ViewIs.is viewIs then Nothing else Just (Common.render (Codec.Reply.toValue actual)))
  -- The projected keywords (CR 613.1f), counted by instance, a lent one's
  -- among them as a Filter counts it (CR 702.1d, Keyword.heldBy).
  Check.Keywords (KeywordsAre.MkKeywordsAre ref keyword count) -> do
    oid <- resolveObject ref gs
    let actual = Map.findWithDefault 0 keyword (Keyword.heldBy (Projection.project oid gs))
    pure (if actual == count then Nothing else Just (Text.pack (show actual)))
  -- The projected mana value (CR 202.3), never the printed card's.
  Check.ManaValue (ManaValueIs.MkManaValueIs ref value) -> do
    oid <- resolveObject ref gs
    let actual = ProjectedCharacteristics.manaValue (Projection.project oid gs)
    pure (if actual == Just value then Nothing else Just (maybe (Text.pack "no mana value") (Text.pack . show) actual))
  Check.Monarch (Crowned.MkCrowned designation expected) -> do
    actual <- traverse labelOf (Turn.holderOf designation gs)
    pure (if actual == expected then Nothing else Just (maybe (Text.pack "nobody") Label.unwrap actual))
  -- The projected values (CR 613.4), never the printed card's.
  Check.PowerToughness (PowerToughnessIs.MkPowerToughnessIs ref power toughness) -> do
    oid <- resolveObject ref gs
    let actual = (,) <$> Projection.powerOf oid gs <*> Projection.toughnessOf oid gs
    pure (if actual == Just (power, toughness) then Nothing else Just (maybe (Text.pack "no power and toughness") (\(p, t) -> Text.pack (show p <> "/" <> show t)) actual))

-- Queues -----------------------------------------------------------------------

-- | The key an entry answered by `pid` would carry now. `pid` is the DECIDER.
whenOf :: GameState.GameState -> PlayerId.PlayerId -> Run When.When
whenOf gs pid = keyAt gs =<< labelOf pid

queueAt :: When.When -> Run (Seq.Seq Timed.Timed)
queueAt key = State.gets (Map.findWithDefault Seq.empty key . queues)

-- | The first move at `key`, skipping checks, which wait for priority.
takeMove :: When.When -> Run (Maybe (Int, Timed.Timed))
takeMove key = do
  entries <- queueAt key
  pure (Foldable.find (isMove . snd) (zip [0 ..] (Foldable.toList entries)))

isMove :: Timed.Timed -> Bool
isMove timed = case Timed.entry timed of
  Entry.Do _ -> True
  Entry.Refuse _ -> True
  Entry.Expect _ -> False

-- | The first move at `key`, for a prompt with no source of its own, which a
-- source qualifier could never match.
takeUnqualified :: When.When -> Text.Text -> Run (Maybe (Int, Timed.Timed))
takeUnqualified key kind = do
  found <- takeMove key
  case found of
    Just (_, timed)
      | Just ref <- Timed.source timed -> failWith (Failure.MkUnexpectedQualifier key kind ref)
    _ -> pure found

-- | The first move at `key` whose source is `source`, else the first with none:
-- several prompts at one moment arrive in the engine's order, which a scenario
-- cannot predict, so a qualified entry is found by its source. Every qualifier
-- at the moment is resolved, so a dangling one fails here rather than sitting
-- in the queue until the end.
takeForSource :: GameState.GameState -> When.When -> ObjectId.ObjectId -> Run (Maybe (Int, Timed.Timed))
takeForSource gs key source = do
  entries <- queueAt key
  let moves = filter (isMove . snd) (zip [0 ..] (Foldable.toList entries))
  qualifiers <- traverse (\(index, timed) -> fmap (\oid -> (index, timed, oid)) (traverse (\ref -> resolveObject ref gs) (Timed.source timed))) moves
  let qualified = Foldable.find (\(_, _, oid) -> oid == Just source) qualifiers
      unqualified = Foldable.find (\(_, _, oid) -> Maybe.isNothing oid) qualifiers
  pure (fmap (\(index, timed, _) -> (index, timed)) (Foldable.asum [qualified, unqualified]))

-- | Takes the entry at `index` of the moment's queue, pausing a replay that
-- has taken as many as it asked for first, at each entry from there on.
popAt :: When.When -> Int -> Run ()
popAt key index = do
  rehearsal <- State.get
  case (stopAt rehearsal, stopHere rehearsal, Seq.lookup index =<< Map.lookup key (queues rehearsal)) of
    (Just limit, Just at, Just timed) | entriesTaken rehearsal >= limit -> State.StateT (\here -> MkPaused (at (entriesTaken here) timed) here (\resumed -> MkDone ((), resumed)))
    _ -> pure ()
  State.modify' $ \resumed ->
    let remaining = case Map.lookup key (queues resumed) of
          Nothing -> queues resumed
          Just entries ->
            let rest = Seq.deleteAt index entries
             in if Seq.null rest then Map.delete key (queues resumed) else Map.insert key rest (queues resumed)
     in resumed {queues = remaining, entriesTaken = entriesTaken resumed + 1}

failWith :: Failure.ScenarioFailure -> Run a
failWith = halt . Failed

-- | CR 108.1: the card the reference gives a name, halting the run for `run`
-- to fetch a name it has not yet been asked.
lookUp :: CardName.CardName -> Run (Maybe Card.Card)
lookUp = fmap fst . referenced

-- | CR 108.1: every card of the reference, read to a depth, halting the run
-- for `run` to fetch them the first time; none for a run holding no
-- reference.
referenceWhole :: Depth -> Run [Card.Card]
referenceWhole deep = do
  rehearsal <- State.get
  case (reference rehearsal, Map.lookup deep (catalogue rehearsal)) of
    (Nothing, _) -> pure []
    (Just _, Just every) -> pure every
    (Just _, Nothing) -> halt (Enumerating deep)

-- | The registry's cards read to a depth, or why its corpus can't say.
enumerated :: (Functor m) => Depth -> Registry.Registry m -> m (Either Failure.ScenarioFailure [Card.Card])
enumerated deep registry =
  let every = case deep of
        Whole -> Registry.cards registry
        Characteristics -> Registry.characteristics registry
   in fmap (either (Left . Failure.MkInvalidCorpus) Right) every

referenced :: CardName.CardName -> Run (Maybe Card.Card, Maybe (Face.Face Card.Card))
referenced name = do
  held <- State.gets reference
  case held of
    Nothing -> pure (Nothing, Nothing)
    Just fetched -> maybe (halt (Fetching name)) pure (Map.lookup name fetched)

-- References -------------------------------------------------------------------

-- | Every live object whose card answers to `name`, or every departed one off
-- CR 608.2h's record, in creation order and in every zone -- the
-- numbering Reference.Printed counts in. The printed card, since a reference
-- names a card rather than asking a rules question about it.
namedObjects :: Existence.Existence -> CardName.CardName -> GameState.GameState -> [ObjectId.ObjectId]
namedObjects existence name gs =
  let wanted = Registry.slugFor name
      matches oid = case Game.cardOfWithLastKnown oid gs of
        Nothing -> False
        Just card -> Foldable.any ((== wanted) . Registry.slugFor . Face.name) (NonEmpty.toList (Card.faces card))
   in filter matches (existing existence gs)

-- | The ids of one existence, in creation order: CR 400.7's new object, or the
-- id its predecessor had, which names no object any more.
existing :: Existence.Existence -> GameState.GameState -> [ObjectId.ObjectId]
existing existence gs = case existence of
  Existence.Live -> Map.keys (GameState.objects gs)
  Existence.Departed -> filter (\x -> Map.notMember x (GameState.objects gs)) (Map.keys (Snapshots.lastKnown (GameState.snapshots gs)))

labelOf :: PlayerId.PlayerId -> Run Label.Label
labelOf pid = State.gets (flip seatLabel pid . Staged.seats . staged)

seatLabel :: Map.Map Label.Label PlayerId.PlayerId -> PlayerId.PlayerId -> Label.Label
seatLabel seats pid = case Foldable.find ((== pid) . snd) (Map.toList seats) of
  Just (label, _) -> label
  Nothing -> Label.MkLabel (Text.pack ("player " <> show (PlayerId.unwrap pid)))

resolvePlayer :: Label.Label -> Run PlayerId.PlayerId
resolvePlayer label = do
  seats <- State.gets (Staged.seats . staged)
  case Map.lookup label seats of
    Just pid -> pure pid
    Nothing -> failWith (Failure.MkNotAPlayer label)

resolveObject :: Reference.Reference -> GameState.GameState -> Run ObjectId.ObjectId
resolveObject ref gs =
  let onStack source sourceOf = do
        wanted <- sourceObject source
        case ( do
                 oid <- TurnRegisters.stack (GameState.turn gs)
                 Just from <- [Game.lookupObject oid gs >>= sourceOf]
                 Monad.guard (from == wanted)
                 pure oid
             ) of
          oid : _ -> pure oid
          [] -> failWith (Failure.MkUnknownObject ref False)
      -- The source may have left the game since (CR 113.7a), so a label is read
      -- off the board without asking that its object still exist.
      sourceObject source = do
        labels <- State.gets (Staged.objects . staged)
        case source of
          Reference.Labelled label | Just oid <- Map.lookup label labels -> pure oid
          _ -> resolveObject source gs
   in case ref of
        Reference.Labelled label -> do
          board <- State.gets staged
          case Map.lookup label (Staged.objects board) of
            Just oid
              | Map.member oid (GameState.objects gs) -> pure oid
              | otherwise -> failWith (Failure.MkUnknownObject ref True)
            Nothing
              | Map.member label (Staged.seats board) -> failWith (Failure.MkNotAnObject ref)
              | otherwise -> failWith (Failure.MkUnknownObject ref False)
        Reference.Printed existence name occurrence -> case occurrence of
          0 -> failWith (Failure.MkUnknownObject ref False)
          _ -> case List.genericDrop (occurrence - 1) (namedObjects existence name gs) of
            oid : _ -> pure oid
            [] -> failWith (Failure.MkUnknownObject ref False)
        Reference.TriggerOf source -> onStack source $ \obj -> case Object.source obj of
          Source.OfTrigger trigger -> Just (TriggeredAbilitySource.source trigger)
          _ -> Nothing
        Reference.AbilityOf source -> onStack source $ \obj -> case Object.source obj of
          Source.OfAbility ability -> Just (ActivatedAbilitySource.source ability)
          _ -> Nothing
        -- Read off the turn's log rather than the stack, so the spell is still named
        -- once it has resolved or been countered: an effect it left behind keeps it as
        -- its source.
        Reference.SpellOf source -> do
          card <- sourceObject source
          case List.reverse (castsOf card gs) of
            oid : _ -> pure oid
            [] -> failWith (Failure.MkUnknownObject ref False)
        Reference.OnStack position -> case position of
          0 -> failWith (Failure.MkUnknownObject ref False)
          _ -> case List.genericDrop (position - 1) (TurnRegisters.stack (GameState.turn gs)) of
            oid : _ -> pure oid
            [] -> failWith (Failure.MkUnknownObject ref False)

-- | The spells this card became on the stack this turn (CR 601.2a), oldest
-- first: each move onto the stack that the card departed for.
castsOf :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
castsOf card gs =
  do
    logged <- Foldable.toList (TurnRegisters.events (GameState.turn gs))
    Just moved <- [Event.Trigger.movedOf (LoggedEvent.event logged)]
    Monad.guard (ZoneChange.departed moved == card)
    Monad.guard (ZoneChange.to moved == Zone.Stack)
    pure (ZoneChange.object moved)

-- | A seat (Left) or an object (Right), for a reference that may name either.
resolveEither :: Reference.Reference -> GameState.GameState -> Run (Either PlayerId.PlayerId ObjectId.ObjectId)
resolveEither ref gs = do
  seats <- State.gets (Staged.seats . staged)
  case ref of
    Reference.Labelled label
      | Just pid <- Map.lookup label seats -> pure (Left pid)
    _ -> fmap Right (resolveObject ref gs)

-- | The one offered recipient a reference names, whatever kind the offer
-- calls it: a planeswalker is offered as one, a creature as another.
-- | The positions of the offered entries in the order named: each name takes
-- the first entry not yet taken whose source it is, and every entry is taken.
orderTriggers :: GameState.GameState -> When.When -> Move.Move -> [Text.Text] -> [TriggerEntry.TriggerEntry] -> [Maybe Reference.Reference] -> Run [Natural.Type.Natural]
orderTriggers gs key verb offers entries named = do
  wanted <- traverse (traverse (\x -> resolveObject x gs)) named
  let sourceOf entry = case TriggerEntry.source entry of
        TriggerSource.OfObject oid -> Just oid
        TriggerSource.Sourceless -> Nothing
      pick taken source = Foldable.find (\i -> Foldable.notElem i taken && fmap sourceOf (Maybe.listToMaybe (drop i entries)) == Just source) [0 .. Foldable.length entries - 1]
      step acc source = acc >>= \taken -> (\i -> Just (taken <> [i])) =<< pick taken source
  case Foldable.foldl' step (Just []) wanted of
    Just order
      | Foldable.length order == Foldable.length entries -> pure (Maybe.mapMaybe Int.toNatural order)
    _ -> failWith (Failure.MkActionNotOffered key verb offers)

describeTriggerSource :: GameState.GameState -> TriggerSource.TriggerSource -> Run Text.Text
describeTriggerSource gs source = case source of
  TriggerSource.OfObject oid -> describeObject gs oid
  TriggerSource.Sourceless -> pure (Text.pack "null")

-- | A ChooseTargets entry's answer: every offered slot named, each with exactly
-- the number of distinct offered recipients it takes.
resolveSlots :: GameState.GameState -> When.When -> Move.Move -> Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> Run (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
resolveSlots gs key verb offered chosen =
  let refused :: Run b
      refused = failWith (Failure.MkActionNotOffered key verb (fmap SlotName.unwrap (Map.keys offered)))
   in -- A slot the entry names empty was announced 0 (announceCounts), so is not asked.
      if Map.keysSet (Map.filter (not . Seq.null) chosen) /= Map.keysSet offered
        then refused
        else
          Map.traverseWithKey
            ( \slot (count, candidates) -> do
                let refs = Foldable.toList (Map.findWithDefault Seq.empty slot chosen)
                undoing <- State.gets reversing
                let unoffered ref = case undoing of
                      Just _ -> fmap (either Recipient.ToPlayer Recipient.ToObject) (resolveEither ref gs)
                      Nothing -> refused
                selected <- fmap Set.fromList (traverse (\ref -> resolveRecipient gs ref candidates (unoffered ref)) refs)
                if Natural.length refs == count && Natural.length selected == count then pure selected else refused
            )
            offered

-- | A refused ChooseTargets entry the prompt refuses already, unless the next
-- entry names other counts than the ones announced from this one: the refusal
-- then goes to the engine, which rejects it and asks the announcement again
-- (CR 603.3d), so the next entry announces its own counts.
refuseTargets :: GameState.GameState -> When.When -> Move.Move -> Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> Run (Maybe (Int, Timed.Timed)) -> Run (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
refuseTargets gs key verb offered chosen select =
  let recounted stopped = do
        next <- select
        let recounts later = Map.filter (> 0) (fmap Natural.length later) /= fmap fst offered
            submit ref candidates = resolveRecipient gs ref candidates (fmap (either Recipient.ToPlayer Recipient.ToObject) (resolveEither ref gs))
        case fmap (Timed.entry . snd) next of
          Just (Entry.Do (Move.ChooseTargets later)) | recounts later -> pure ()
          Just (Entry.Refuse (Move.ChooseTargets later)) | recounts later -> pure ()
          _ -> halt stopped
        Map.traverseWithKey
          (\slot refs -> fmap Set.fromList (traverse (\ref -> submit ref (maybe Set.empty snd (Map.lookup slot offered))) (Foldable.toList refs)))
          (Map.filter (not . Seq.null) chosen)
      refusedAlready failure = case failure of
        Failure.MkActionNotOffered {} -> True
        Failure.MkUnofferedObject {} -> True
        _ -> False
   in State.StateT $ \before -> catchHalt (State.runStateT (resolveSlots gs key verb offered chosen) before) $ \stopped -> case stopped of
        Failed failure | refusedAlready failure -> State.runStateT (recounted stopped) before
        _ -> MkHalted stopped

-- | Fails the run on a target entry naming a slot its triggered ability does
-- not have, which a refusal would otherwise pass over as refused already. A
-- slot "of each opponent" has a copy per player (Target.announcedSlots).
knownSlots :: GameState.GameState -> When.When -> Move.Move -> ObjectId.ObjectId -> Map.Map SlotName.SlotName a -> Run ()
knownSlots gs key verb asking chosen = case Game.lookupObject asking gs of
  Just obj
    | Source.OfTrigger source <- Object.source obj,
      Just controller <- Projection.controllerOf asking gs ->
        let printed = Modal.allTargetSlots (TriggeredAbility.modal (TriggeredAbilitySource.ability source))
            slots = Map.keysSet (Target.announcedSlots controller (TriggeredAbilitySource.source source) gs printed)
         in case Set.lookupMin (Set.difference (Map.keysSet chosen) slots) of
              Just unknown -> failWith (Failure.MkUnknownSlot key verb (SlotName.unwrap unknown) (fmap SlotName.unwrap (Set.toList slots)))
              Nothing -> pure ()
  _ -> pure ()

-- | Whether every target an entry names is among its slot's candidates. A
-- slot the announcement does not offer, a fixed-count one, is judged by the
-- ChooseTargets that follows (Yoshimaru, Scrappy Stray's "another target
-- creature you control").
offersAll :: GameState.GameState -> Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> Run Bool
offersAll gs offered chosen =
  fmap Foldable.and . sequenceA $
    do
      (slot, refs) <- Map.toList chosen
      Just (_, candidates) <- [Map.lookup slot offered]
      ref <- Foldable.toList refs
      pure
        (fmap (\target -> Foldable.any (matchesRecipient target) candidates) (resolveEither ref gs))

-- | How many targets each offered slot's entry names, within CR 601.2c's range.
announceSlots :: When.When -> Move.Move -> Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> Run (Map.Map SlotName.SlotName Natural.Type.Natural)
announceSlots key verb offered chosen
  -- A superset: a fixed-count slot beside the announced ones is named by the
  -- entry but announced by nobody (Capricious Efreet's "target ... you
  -- control"); the ChooseTargets that follows holds the entry to every key.
  | Set.isSubsetOf (Map.keysSet offered) (Map.keysSet chosen) = announceCounts key verb offered chosen
  | otherwise = failWith (Failure.MkActionNotOffered key verb (fmap SlotName.unwrap (Map.keys offered)))

-- | Whether an announcement leaves no ChooseTargets to follow: every slot
-- takes none of its candidates or all of them, and the entry names no other
-- slot. CR 601.2c then has one answer, which the engine binds unasked, so the
-- names must be exactly those candidates.
forcedAnnouncement :: GameState.GameState -> When.When -> Move.Move -> Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> Map.Map SlotName.SlotName Natural.Type.Natural -> Run Bool
forcedAnnouncement gs key verb offered chosen counts =
  let refused :: Run b
      refused = failWith (Failure.MkActionNotOffered key verb (fmap SlotName.unwrap (Map.keys offered)))
      takes slot (_, candidates) = let n = Map.findWithDefault 0 slot counts in n == 0 || n == Natural.length candidates
      forced = Foldable.and (Map.mapWithKey takes offered) && Set.isSubsetOf (Map.keysSet (Map.filter (not . Seq.null) chosen)) (Map.keysSet offered)
      check slot (_, candidates) = do
        let refs = Foldable.toList (Map.findWithDefault Seq.empty slot chosen)
        resolved <- traverse (\ref -> resolveRecipient gs ref candidates refused) refs
        Monad.unless (Foldable.null refs || Set.fromList resolved == candidates) refused
   in if forced then Map.traverseWithKey check offered >> pure True else pure False

-- | The counts an entry names, a slot it omits naming 0, failing unless each
-- is within its slot's range.
announceCounts :: When.When -> Move.Move -> Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> Run (Map.Map SlotName.SlotName Natural.Type.Natural)
announceCounts key verb offered chosen
  | countsOffered offered chosen = pure (Map.mapWithKey (\slot _ -> namedIn chosen slot) offered)
  | otherwise = failWith (Failure.MkActionNotOffered key verb (fmap SlotName.unwrap (Map.keys offered)))

-- | Whether an entry names, for every offered slot, a count within its range;
-- a slot it omits names 0 targets.
countsOffered :: Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> Bool
countsOffered offered chosen =
  Foldable.and
    ( Map.mapWithKey
        ( \slot (range, candidates) ->
            let n = namedIn chosen slot
             in TargetCount.least range <= n && n <= TargetCount.ceilingOn (Natural.length candidates) range
        )
        offered
    )

namedIn :: Map.Map SlotName.SlotName (Seq.Seq Reference.Reference) -> SlotName.SlotName -> Natural.Type.Natural
namedIn chosen slot = Natural.length (Map.findWithDefault Seq.empty slot chosen)

-- | Whether a recipient is the player or object a reference resolved to.
matchesRecipient :: Either PlayerId.PlayerId ObjectId.ObjectId -> Recipient.Recipient -> Bool
matchesRecipient target recipient = case target of
  Left pid -> recipient == Recipient.ToPlayer pid
  Right oid -> Recipient.objectOf recipient == Just oid

resolveRecipient :: GameState.GameState -> Reference.Reference -> Set.Set Recipient.Recipient -> Run Recipient.Recipient -> Run Recipient.Recipient
resolveRecipient gs ref offered unmatched = do
  target <- resolveEither ref gs
  case filter (matchesRecipient target) (Set.toList offered) of
    [recipient] -> pure recipient
    _ -> unmatched

-- | resolveObject, plus the check that the prompt offered what it found:
-- otherwise the engine drops the non-candidate after the entry was taken, and
-- the scenario passes proving nothing.
resolveOffered :: GameState.GameState -> When.When -> Text.Text -> [ObjectId.ObjectId] -> Reference.Reference -> Run ObjectId.ObjectId
resolveOffered gs key kind offered ref = do
  oid <- resolveObject ref gs
  if Foldable.elem oid offered
    then pure oid
    else do
      offers <- describeAll gs offered
      failWith (Failure.MkUnofferedObject key kind (Codec.Reference.toText ref) offers)

resolveBlock :: GameState.GameState -> When.When -> Text.Text -> [ObjectId.ObjectId] -> (Reference.Reference, Set.Set Reference.Reference) -> Run (ObjectId.ObjectId, Set.Set ObjectId.ObjectId)
resolveBlock gs key kind offered (blocker, attackers) = do
  blockerId <- resolveOffered gs key kind offered blocker
  attackerIds <- traverse (resolveOffered gs key kind offered) (Set.toAscList attackers)
  pure (blockerId, Set.fromList attackerIds)

-- | CR 510.1b-d: a recipient must be one the prompt offered a threshold for.
resolveDamage :: GameState.GameState -> When.When -> Text.Text -> Set.Set Recipient.Recipient -> (Reference.Reference, Natural.Type.Natural) -> Run (Recipient.Recipient, Natural.Type.Natural)
resolveDamage gs key kind offered (ref, amount) = do
  offers <- describeAll gs (Maybe.mapMaybe Recipient.objectOf (Set.toList offered))
  recipient <- resolveRecipient gs ref offered (failWith (Failure.MkUnofferedObject key kind (Codec.Reference.toText ref) offers))
  pure (recipient, amount)

-- Rendering --------------------------------------------------------------------

-- | How a failure names an object: its label, or its card name and occurrence,
-- the two ways a scenario could have written it.
describeObject :: GameState.GameState -> ObjectId.ObjectId -> Run Text.Text
describeObject gs oid = do
  labels <- State.gets (Staged.objects . staged)
  pure (Codec.Reference.toText (referenceTo labels gs oid))

-- | An object as a scenario names it: by its label, its card's name and
-- occurrence, live or departed, or the spell or ability a labelled card became
-- or made; one none of those reach as @object@ and its id, which no reference
-- reads back.
referenceTo :: Map.Map Label.Label ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Reference.Reference
referenceTo labels gs oid =
  let -- A source is named as the first live object of its name, which is how a
      -- scenario writes "trigger of Ravenous Rats" (Parun.ScenarioSpec's life
      -- triggers), and not by the occurrence a departed one would carry.
      sourceOf source = case Foldable.find ((== source) . snd) (Map.toAscList labels) of
        Just (label, _) -> Reference.Labelled label
        Nothing -> case Game.cardOfWithLastKnown source gs of
          Just card -> Reference.Printed Existence.Live (Face.name (NonEmpty.head (Card.faces card))) 1
          Nothing -> unreached source
      printed existence card =
        let name = Face.name (NonEmpty.head (Card.faces card))
         in Reference.Printed existence name (Natural.length (takeWhile (/= oid) (namedObjects existence name gs)) + 1)
      unreached o = Reference.Printed Existence.Live (CardName.MkCardName (Text.pack ("object " <> show (ObjectId.unwrap o)))) 1
   in case Foldable.find ((== oid) . snd) (Map.toAscList labels) of
        Just (label, _) -> Reference.Labelled label
        Nothing -> case Game.cardOf oid gs of
          Nothing -> case fmap Object.source (Game.lookupObject oid gs) of
            Just (Source.OfTrigger trigger) -> Reference.TriggerOf (sourceOf (TriggeredAbilitySource.source trigger))
            Just (Source.OfAbility ability) -> Reference.AbilityOf (sourceOf (ActivatedAbilitySource.source ability))
            _ -> case ( do
                          (label, card) <- Map.toAscList labels
                          Monad.guard (Foldable.elem oid (castsOf card gs))
                          pure label
                      ) of
              label : _ -> Reference.SpellOf (Reference.Labelled label)
              [] -> maybe (unreached oid) (printed Existence.Departed) (Game.cardOfWithLastKnown oid gs)
          Just card -> printed Existence.Live card

-- | Each action's line among `actions`, in their order, as a scenario's Take
-- and Offered view name it (Parun.Scenario.Offer).
actionLines :: GameState.GameState -> [Action.Action] -> Run [Text.Text]
actionLines gs actions = do
  namer <- namerFor gs
  pure (Offer.linesOf (fmap (Offer.offer namer gs) actions))

-- | Objects and seats as the runner's messages name them.
namerFor :: GameState.GameState -> Run Reply.Namer
namerFor gs = do
  labels <- State.gets (Staged.objects . staged)
  seats <- State.gets (Staged.seats . staged)
  pure
    Reply.MkNamer
      { Reply.nameObject = referenceTo labels gs,
        Reply.namePlayer = seatLabel seats
      }

renderView :: GameState.GameState -> Maybe AskedPrompt -> ViewIs.ViewIs -> Run ReplyType.Reply
renderView gs asked viewIs =
  let texts :: Run [Text.Text] -> Run ReplyType.Reply
      texts = fmap (ReplyType.Array . fmap ReplyType.Text)
      named :: Run Label.Label -> Run ReplyType.Reply
      named = fmap (ReplyType.Text . Label.unwrap)
      needPlayer = maybe (failWith (Failure.MkCheckFailed Nothing (Check.View viewIs) (Text.pack "this view needs a player") Seq.empty)) resolvePlayer (ViewIs.player viewIs)
      needObject = maybe (failWith (Failure.MkCheckFailed Nothing (Check.View viewIs) (Text.pack "this view needs an object") Seq.empty)) (\x -> resolveObject x gs) (ViewIs.object viewIs)
      turnEvents = Foldable.toList (TurnRegisters.events (GameState.turn gs))
      -- What a seat was shown in the given turn's log, in order.
      witnessedIn events = do
        pid <- needPlayer
        let nameOf snapshot = Text.intercalate (Text.pack " // ") (fmap CardName.unwrap (Set.toAscList (ProjectedCharacteristics.names snapshot)))
            -- CR 701.38a: "<voter> voted <choice>", an object by its name as
            -- voted for, so one that has since left still names itself, and a
            -- player by seat label.
            voted ballot = do
              voter <- labelOf (Ballot.voter ballot)
              choice <- case Ballot.choice ballot of
                BallotChoice.ForObject snapshot -> pure (nameOf (ObjectSnapshot.characteristics snapshot))
                BallotChoice.ForWord word -> pure (SlotName.unwrap word)
                BallotChoice.ForPlayer candidate -> Label.unwrap <$> labelOf candidate
              pure (Label.unwrap voter <> Text.pack " voted " <> choice)
            secretly verb c = do
              chooser <- labelOf (SecretChoice.player c)
              what <- case SecretChoice.choice c of
                AnnouncedChoice.MkSubtype subtype -> pure (Text.pack (show subtype))
                AnnouncedChoice.MkNumber n -> pure (Text.pack (show n))
                AnnouncedChoice.MkCard oid -> describeObject gs oid
                AnnouncedChoice.MkPlayer picked -> Label.unwrap <$> labelOf picked
                other -> pure (Text.pack (show other))
              pure [Label.unwrap chooser <> Text.pack verb <> what]
            shown logged = case LoggedEvent.event logged of
              GameEvent.Revealed revealed -> pure [nameOf (Revealed.characteristics revealed)]
              GameEvent.Looked looked -> pure [nameOf (Looked.characteristics looked)]
              GameEvent.Voted vote -> fmap pure (voted (Voted.ballot vote))
              -- An open vote's ballots were each shown as they were cast.
              GameEvent.VoteFinished vote -> if VoteFinished.secret vote then traverse voted (Foldable.toList (VoteFinished.ballots vote)) else pure []
              -- A Killer Among Us's ruling: "<player> secretly chose
              -- <subtype>" (or a number, a permanent or a player), then "<player> revealed
              -- <subtype>".
              GameEvent.ChoseSecretly c -> secretly " secretly chose " (ChoseSecretly.choice c)
              GameEvent.ChoiceRevealed c -> secretly " revealed " c
              -- CR 608.2d: "<guesser> guessed yes" (or "no"), Liar's
              -- Pendulum's guess as its controller hears it.
              GameEvent.Announced Announced.MkAnnounced {Announced.player = guesser, Announced.choice = AnnouncedChoice.MkGuess answer} -> do
                who <- labelOf guesser
                pure [Label.unwrap who <> Text.pack (case answer of GuessAnswer.Holds -> " guessed yes"; GuessAnswer.DoesNotHold -> " guessed no")]
              -- CR 608.2d: "<guesser> guessed <n>" (The Toymaker's Trap).
              GameEvent.Announced Announced.MkAnnounced {Announced.player = guesser, Announced.choice = AnnouncedChoice.MkNumberGuess n} -> do
                who <- labelOf guesser
                pure [Label.unwrap who <> Text.pack (" guessed " <> show n)]
              -- CR 608.2d: "<chooser> chose <n>", a number announced or
              -- revealed (Menacing Ogre).
              GameEvent.Announced Announced.MkAnnounced {Announced.player = chooser, Announced.choice = AnnouncedChoice.MkNumber n} -> do
                who <- labelOf chooser
                pure [Label.unwrap who <> Text.pack (" chose " <> show n)]
              -- CR 608.2d: "<chooser> chose <word>" (Prisoner's Dilemma).
              GameEvent.Announced Announced.MkAnnounced {Announced.player = chooser, Announced.choice = AnnouncedChoice.MkWord word} -> do
                who <- labelOf chooser
                pure [Label.unwrap who <> Text.pack " chose " <> word]
              _ -> pure []
        texts (Foldable.concat <$> traverse shown (filter (\logged -> Visibility.witnessed (Viewpoint.Seat pid) logged == Visibility.Type.Visible) events))
      -- A source dealing (or kept from dealing) an amount to a recipient.
      share source recipient amount = do
        from <- describeObject gs source
        to <- case recipient of
          Recipient.ToPlayer pid -> Label.unwrap <$> labelOf pid
          _ -> maybe (pure (Text.pack (show recipient))) (describeObject gs) (Recipient.objectOf recipient)
        pure (ReplyType.Array [ReplyType.Text from, ReplyType.Text to, ReplyType.Number (toInteger amount)])
   in case ViewIs.view viewIs of
        View.Stack -> texts (describeAll gs (TurnRegisters.stack (GameState.turn gs)))
        View.Step -> pure (ReplyType.Text (Text.pack (Codec.Phase.flatName (TurnRegisters.phase (GameState.turn gs)))))
        View.Offered -> do
          pid <- needPlayer
          texts (actionLines gs (ActionEngine.legalActions pid gs))
        View.Prompt -> case asked of
          Nothing -> failWith (Failure.MkCheckFailed Nothing (Check.View viewIs) (Text.pack "this view is read at a prompt other than priority, not in final") Seq.empty)
          Just (MkAskedPrompt prompt) -> do
            namer <- namerFor gs
            pure (ReplyType.Object [(Text.pack "kind", ReplyType.Text (Prompt.kindOf prompt)), (Text.pack "offer", PromptOffer.offerOf namer gs prompt)])
        View.AttachedTo -> do
          oid <- needObject
          case Game.lookupObject oid gs >>= Object.attachedTo of
            Nothing -> pure ReplyType.Null
            Just recipient -> case Recipient.objectOf recipient of
              Just host -> fmap ReplyType.Text (describeObject gs host)
              Nothing -> case recipient of
                Recipient.ToPlayer pid -> named (labelOf pid)
                _ -> pure (ReplyType.Text (Text.pack (show recipient)))
        View.Controller -> do
          oid <- needObject
          maybe (pure ReplyType.Null) (named . labelOf) (Projection.controllerOf oid gs)
        View.Owner -> do
          oid <- needObject
          maybe (pure ReplyType.Null) (named . labelOf . Object.owner) (Game.lookupObject oid gs)
        View.Result -> case GameState.result gs of
          Nothing -> pure ReplyType.Null
          Just (Result.Won pid) -> fmap (\l -> ReplyType.Object [(Text.pack "won", ReplyType.Text (Label.unwrap l))]) (labelOf pid)
          Just (Result.TeamWon team) -> pure (ReplyType.Object [(Text.pack "teamWon", ReplyType.Number (toInteger (TeamId.unwrap team)))])
          Just Result.Drawn -> pure (ReplyType.Text (Text.pack "Drawn"))
        View.ActivePlayer -> named (labelOf (TurnRegisters.activePlayer (GameState.turn gs)))
        View.Priority -> maybe (pure ReplyType.Null) (named . labelOf) (TurnRegisters.priority (GameState.turn gs))
        View.Zone -> do
          pid <- needPlayer
          zone <- maybe (failWith (Failure.MkCheckFailed Nothing (Check.View viewIs) (Text.pack "this view needs a zone") Seq.empty)) pure (ViewIs.zone viewIs)
          texts (describeAll gs (Game.zoneMembers zone pid gs))
        View.Colors -> do
          oid <- needObject
          pure (ReplyType.Array (fmap (ReplyType.Text . Text.pack . show) (Set.toList (Projection.colorsOf oid gs))))
        View.ManaPool -> do
          pid <- needPlayer
          pure (encoded Codec.Mana.codec (Map.findWithDefault (Mana.Type.MkMana []) pid (GameState.manaPool gs)))
        View.Speed -> do
          pid <- needPlayer
          pure (maybe ReplyType.Null (ReplyType.Number . toInteger) (Map.lookup pid (GameState.players gs) >>= Player.speed))
        View.ContraptionDeck -> do
          pid <- needPlayer
          texts (describeAll gs (Game.sideDeckOf SideDeck.Contraption pid gs))
        View.CrankCounter -> do
          pid <- needPlayer
          pure (encoded Codec.Designation.codec (Contraption.crankCounterOf pid gs))
        View.OutsideTheGame -> do
          pid <- needPlayer
          let pool = foldMap (Map.toAscList . Map.filter (> 0) . Player.outsideTheGame) (Map.lookup pid (GameState.players gs))
              nameOf printingId = maybe (Text.pack "unknown") (CardName.unwrap . Face.name . NonEmpty.head . Card.faces . Printing.card) (Game.printingOf printingId gs)
          pure (ReplyType.Array (fmap (\(printingId, n) -> ReplyType.Array [ReplyType.Text (nameOf printingId), ReplyType.Number (toInteger n)]) pool))
        View.Daytime -> pure (maybe ReplyType.Null (encoded Codec.Daytime.codec) (GameState.daytime gs))
        View.Protector -> do
          oid <- needObject
          maybe (pure ReplyType.Null) (named . labelOf) (Game.lookupObject oid gs >>= Object.protector)
        View.Designations -> case (ViewIs.object viewIs, ViewIs.player viewIs) of
          (Just _, Nothing) -> do
            oid <- needObject
            pure (ReplyType.Array (foldMap (fmap (encoded Codec.Designation.codec) . Set.toList . Object.designations) (Game.lookupObject oid gs)))
          (Nothing, Just _) -> do
            pid <- needPlayer
            pure (ReplyType.Array (foldMap (fmap (encoded Codec.PlayerDesignation.codec) . Set.toList . Player.designations) (Map.lookup pid (GameState.players gs))))
          _ -> failWith (Failure.MkCheckFailed Nothing (Check.View viewIs) (Text.pack "this view needs an object or a player") Seq.empty)
        View.Supertypes -> do
          oid <- needObject
          pure (ReplyType.Array (fmap (ReplyType.Text . Text.pack . show) (Set.toList (Projection.supertypesOf oid gs))))
        View.CommanderDamage -> do
          pid <- needPlayer
          let dealt = foldMap (Map.toList . Player.commanderDamage) (Map.lookup pid (GameState.players gs))
              nameOf identity = maybe (Text.pack "unknown") CardName.unwrap (Commander.designatedName identity gs)
          pure (ReplyType.Array (fmap (\(identity, amount) -> ReplyType.Array [ReplyType.Text (nameOf identity), ReplyType.Number (toInteger amount)]) dealt))
        View.RingBearer -> do
          oid <- needObject
          maybe (pure ReplyType.Null) (named . labelOf) (Game.lookupObject oid gs >>= Object.ringBearerFor)
        View.OwnershipChanges -> do
          rows <- Traversable.for (Foldable.toList (Ante.ownershipChanges gs)) $ \change -> do
            let oid = OwnershipChange.object change
                -- One card of a merged or melded permanent is named by its
                -- printing, the object being several cards, and so is a card
                -- that left the game with its owner (CR 800.4a).
                ofSeveral = maybe True (not . Seq.null . Game.componentsOf . Object.source) (Game.lookupObject oid gs)
                printed = maybe (Text.pack "unknown") (CardName.unwrap . Face.name . NonEmpty.head . Card.faces . Printing.card) (Game.printingOf (OwnershipChange.card change) gs)
            card <- if ofSeveral then pure printed else describeObject gs oid
            fromLabel <- labelOf (OwnershipChange.startingOwner change)
            toLabel <- labelOf (OwnershipChange.owner change)
            pure (ReplyType.Array (fmap ReplyType.Text [card, Label.unwrap fromLabel, Label.unwrap toLabel]))
          pure (ReplyType.Array rows)
        View.Seers -> do
          oid <- needObject
          let seers = filter (\pid -> Visibility.sees (Viewpoint.Seat pid) oid gs == Visibility.Type.Visible) (GameState.seating gs)
          labels <- traverse labelOf seers
          pure (ReplyType.Array (fmap (ReplyType.Text . Label.unwrap) labels))
        View.Asked -> do
          nesting <- State.gets depth
          let turn = TurnRegisters.turnNumber (GameState.turn gs)
              row (_, _, decider, kind) = ReplyType.Array [maybe ReplyType.Null (ReplyType.Text . Label.unwrap) decider, ReplyType.Text kind]
          pure . ReplyType.Array . fmap row . filter (\(within, at, _, _) -> within == nesting && at == turn) . Foldable.toList =<< State.gets promptsAsked
        View.DamageDealt -> do
          rows <- traverse (\de -> share (DamageEvent.source de) (DamageEvent.target de) (DamageEvent.amount de)) (Maybe.mapMaybe (Event.Damage.damageOf . LoggedEvent.event) turnEvents)
          pure (ReplyType.Array rows)
        View.Prevented -> do
          let prevented logged = case LoggedEvent.event logged of
                GameEvent.DamagePrevented p -> Just p
                _ -> Nothing
              shares p = sequenceA $ do
                (source, byRecipient) <- Map.toAscList (DamagePrevented.amounts p)
                (recipient, amount) <- Map.toAscList byRecipient
                pure (share source recipient amount)
          rows <- traverse shares (Maybe.mapMaybe prevented turnEvents)
          pure (ReplyType.Array (fmap ReplyType.Array rows))
        View.Witnessed -> witnessedIn turnEvents
        View.WitnessedEndedGames -> witnessedIn (foldMap (Foldable.toList . EndedGame.events) (Turn.lately gs))
        View.ChosenNumbers -> do
          pid <- needPlayer
          oid <- needObject
          let seen = PlayerView.objectView (Viewpoint.Seat pid) gs oid
              chosen = foldMap (Foldable.concatMap Map.toAscList . Map.elems . ObjectChoices.numberBy . ObjectView.chosen) seen
              own = foldMap (Foldable.concatMap NonEmpty.toList . Map.elems . ObjectChoices.number . ObjectView.chosen) seen
          rows <- traverse (\(chooser, n) -> fmap (\l -> ReplyType.Array [ReplyType.Text (Label.unwrap l), ReplyType.Number (toInteger n)]) (labelOf chooser)) chosen
          pure (ReplyType.Array (rows <> fmap (\n -> ReplyType.Array [ReplyType.Null, ReplyType.Number (toInteger n)]) own))

-- | A value as its codec writes it, for a View to compare.
encoded :: Codec.Codec a -> a -> ReplyType.Reply
encoded codec = Either.fromRight ReplyType.Null . Codec.Reply.fromValue . Codec.encode codec

describeAll :: GameState.GameState -> [ObjectId.ObjectId] -> Run [Text.Text]
describeAll gs = traverse (describeObject gs)

describeTarget :: GameState.GameState -> AttackTarget.AttackTarget -> Run Text.Text
describeTarget gs target = case target of
  AttackTarget.OfPlayer pid -> fmap (Codec.Reference.toText . Reference.Labelled) (labelOf pid)
  AttackTarget.OfPlaneswalker oid -> describeObject gs oid
  AttackTarget.OfBattle oid -> describeObject gs oid

-- | One line per failure, naming entries in the JSON a scenario writes them in.
render :: Failure.ScenarioFailure -> Text.Text
render failure = case failure of
  Failure.MkDuplicateLabel label -> Label.unwrap label <> Text.pack " labels two things on the board"
  Failure.MkUnknownActivePlayer label -> Label.unwrap label <> Text.pack " is active but has no seat"
  Failure.MkUnknownController label -> Label.unwrap label <> Text.pack " controls a placed card but has no seat"
  Failure.MkUnknownCard name -> Text.pack "no card named " <> CardName.unwrap name
  Failure.MkUnknownStickerSheet name -> Text.pack "no sticker sheet is named " <> name
  Failure.MkInvalidCorpus corpus -> Text.pack (Exception.displayException corpus)
  Failure.MkUnreadableDeck label problem -> Label.unwrap label <> Text.pack "'s deck: " <> problem
  Failure.MkUnknownPlacedSticker placed -> Label.unwrap (PlacedSticker.owner placed) <> Text.pack " has no such sticker on its sheets"
  Failure.MkUnknownProtector label -> Label.unwrap label <> Text.pack " protects a placed battle but has no seat"
  Failure.MkUnknownOwner label -> Label.unwrap label <> Text.pack " owns a spell on the stack but has no seat"
  Failure.MkUnannouncedSpell name -> Text.pack "a spell " <> CardName.unwrap name <> Text.pack " placed on the stack with a mode or target to choose"
  Failure.MkUnknownFace name face -> CardName.unwrap name <> Text.pack " has no face named " <> CardName.unwrap face
  Failure.MkIllegalAttachment label -> Text.pack "a placement cannot be attached to " <> Label.unwrap label
  Failure.MkIllegalEmperor label -> Label.unwrap label <> Text.pack " is an emperor on no team, or not its team's only one"
  Failure.MkUnsharedLife label -> Label.unwrap label <> Text.pack "'s life differs from a teammate's, but the team shares one total"
  Failure.MkMisseated label -> Label.unwrap label <> Text.pack " sits where the board's teams and emperors don't allow"
  Failure.MkTokenOffBattlefield name -> Text.pack "a token " <> CardName.unwrap name <> Text.pack " placed off the battlefield"
  Failure.MkExiledWithOutsideExile name -> CardName.unwrap name <> Text.pack " exiled with cards of a name, placed outside exile"
  Failure.MkUnknownMonarch label -> Label.unwrap label <> Text.pack " holds a crown or the initiative but has no seat"
  Failure.MkUnknownObject ref known ->
    Codec.Reference.toText ref
      <> Text.pack " names nothing in the game"
      <> (if known then Text.pack " (the board did label it, so it has since left)" else Text.empty)
  Failure.MkNotAnObject ref -> Codec.Reference.toText ref <> Text.pack " names a seat, not an object"
  Failure.MkNotAPlayer label -> Label.unwrap label <> Text.pack " names no seat"
  Failure.MkUnofferedObject key kind named offers ->
    renderWhen key <> Text.pack ": the " <> kind <> Text.pack " prompt did not offer " <> named <> renderOffers offers
  Failure.MkUnknownSlot key verb slot slots ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " names a slot " <> slot <> Text.pack " its ability does not have; it has " <> Text.intercalate (Text.pack ", ") slots
  Failure.MkUnexpectedQualifier key kind ref ->
    renderWhen key <> Text.pack ": " <> kind <> Text.pack " has no source, so the source " <> Codec.Reference.toText ref <> Text.pack " matches nothing"
  Failure.MkUnscheduledPrompt nesting turn step decider kind offers ->
    renderLocation nesting turn step decider <> Text.pack ": nothing is scheduled for the " <> kind <> Text.pack " prompt" <> renderOffers offers
  Failure.MkUnexpectedPrompt key entry kind offers ->
    renderWhen key <> Text.pack ": " <> renderEntry entry <> Text.pack " does not answer the " <> kind <> Text.pack " prompt" <> renderOffers offers
  Failure.MkActionNotOffered key verb offers ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " was not offered" <> renderOffers offers
  Failure.MkAmbiguousAction key verb offers ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " matched more than one offer" <> renderOffers offers
  Failure.MkUnexpectedActionChoice key verb kind offers ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " has no answer for the " <> kind <> Text.pack " prompt" <> renderOffers offers
  Failure.MkUnofferedAnswer key verb kind ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " is not among what the " <> kind <> Text.pack " prompt offered; flag it unoffered if that is the point"
  Failure.MkOfferedAnswer key verb kind ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " is flagged unoffered, but the " <> kind <> Text.pack " prompt offered it"
  Failure.MkUnusedActionChoices key verb choices ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " finished without using " <> Common.render (Codec.encode Codec.Choices.codec choices)
  Failure.MkUnmadeMove key verb ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " was taken, but the engine reversed it"
  Failure.MkUnrefusedMove key verb next ->
    renderWhen key <> Text.pack ": " <> renderMove verb <> Text.pack " stood; " <> maybe (Text.pack "nothing was asked again") (\k -> Text.pack "the next prompt was " <> k) next
  Failure.MkUnloggedChanges nesting turn step found ->
    renderLocation nesting turn step Nothing <> Text.pack ": the event log does not account for the board: " <> Text.intercalate (Text.pack "; ") (fmap renderDiscrepancy (NonEmpty.toList found))
  Failure.MkUnreachedEntries turn step timed ->
    renderTimeds timed <> Text.pack " never came; the game stopped at " <> renderLocation 0 turn step Nothing
  Failure.MkUnrunChecks turn step timed ->
    renderTimeds timed <> Text.pack " never ran; the game stopped at " <> renderLocation 0 turn step Nothing
  Failure.MkCheckFailed key check observed skipped ->
    maybe (Text.pack "at the end") renderWhen key
      <> Text.pack ": "
      <> Common.render (Codec.encode Codec.Check.codec check)
      <> Text.pack " failed; it was "
      <> observed
      <> (if Seq.null skipped then Text.empty else Text.pack "; before it, " <> renderTimeds skipped <> Text.pack " never ran")

renderDiscrepancy :: Discrepancy.Discrepancy -> Text.Text
renderDiscrepancy discrepancy = case discrepancy of
  Discrepancy.MkIdleEvent event -> Text.pack ("logged a change that did not happen, " <> show event)
  Discrepancy.MkTapState oid expected actual -> Text.pack ("object " <> show (ObjectId.unwrap oid) <> " is " <> show actual <> ", the log says " <> show expected)
  Discrepancy.MkLife pid expected actual -> Text.pack ("player " <> show (PlayerId.unwrap pid) <> " has " <> show actual <> " life, the log says " <> show expected)
  Discrepancy.MkCounters oid kind expected actual -> Text.pack ("object " <> show (ObjectId.unwrap oid) <> " has " <> show actual <> " " <> show kind <> " counters, the log says " <> show expected)
  Discrepancy.MkAttachment oid expected actual -> Text.pack ("object " <> show (ObjectId.unwrap oid) <> " is attached to " <> show actual <> ", the log says " <> show expected)

renderWhen :: When.When -> Text.Text
renderWhen key = renderLocation (When.depth key) (When.turn key) (When.phase key) (Just (When.player key))

-- | A moment as a scenario names it, its depth only when it is a subgame's
-- (CR 730.1a).
renderLocation :: Natural.Type.Natural -> Natural.Type.Natural -> Phase.Phase -> Maybe Label.Label -> Text.Text
renderLocation nesting turn step decider =
  Text.intercalate
    (Text.pack ", ")
    ( ( do
          Monad.guard (nesting > 0)
          [Text.pack ("depth " <> show nesting)]
      )
        <> [Text.pack ("turn " <> show turn), Text.pack (Codec.Phase.flatName step)]
        <> foldMap (pure . Label.unwrap) decider
    )

renderMove :: Move.Move -> Text.Text
renderMove = Common.render . Codec.encode Codec.Move.codec

renderEntry :: Entry.Entry -> Text.Text
renderEntry entry = case entry of
  Entry.Do verb -> renderMove verb
  Entry.Refuse verb -> Text.pack "refused " <> renderMove verb
  Entry.Expect check -> Common.render (Codec.encode Codec.Check.codec check)

renderTimeds :: Seq.Seq Timed.Timed -> Text.Text
renderTimeds = Text.intercalate (Text.pack "; ") . fmap (Common.render . Codec.encode Codec.Timed.codec) . Foldable.toList

renderOffers :: [Text.Text] -> Text.Text
renderOffers offers =
  if Foldable.null offers
    then Text.empty
    else Text.pack "; it offered " <> Text.intercalate (Text.pack ", ") offers
