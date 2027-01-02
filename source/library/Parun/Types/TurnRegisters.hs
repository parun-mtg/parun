{-# LANGUAGE Safe #-}

module Parun.Types.TurnRegisters where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.EndTurnSignal as EndTurnSignal
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PastRoll as PastRoll
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnOpening as TurnOpening
import qualified Parun.Types.TurnResume as TurnResume

-- | CR 500 / 807.4b: a turn's position and its per-turn tallies, held as
-- GameState.turn while worked and parked on GameState.parkedTurns while another
-- Grand Melee turn is.
data TurnRegisters = MkTurnRegisters
  { activePlayer :: PlayerId.PlayerId,
    phase :: Phase.Phase,
    -- | CR 500: the steps still scheduled this turn, in order, after `phase`.
    remaining :: Seq.Seq Phase.Phase,
    -- | CR 500.1: whether this turn takes its phases in reverse (Topsy Turvy), fixed as it begins.
    phasesReversed :: Bool,
    -- | CR 405.1 / 807.5: the stack, top first; in Grand Melee its turn marker's own alone.
    stack :: [ObjectId.ObjectId],
    -- | CR 610.3a / 610.3b: the first event group after each object was stacked or triggered.
    stackedIn :: Map.Map ObjectId.ObjectId EventGroup.EventGroup,
    priority :: Maybe PlayerId.PlayerId,
    -- | CR 117.4 / 805.5b: who has passed in succession since the last action, resolution or grant.
    passed :: Set.Set PlayerId.PlayerId,
    -- | CR 508/509. Lives for one combat phase; cleared at CR 511.
    combat :: Combat.Combat,
    -- | CR 608.2i: what happened this turn, in order, each entry stamped with its EventGroup.
    --
    -- A history read takes every running turn's, less what came before the
    -- first turn (Parun.Engine.Turn.eventsThisTurn), and a new one owes an arm
    -- in Parun.Engine.Interchangeable.Mentions (CR 733.3).
    events :: Seq.Seq LoggedEvent.LoggedEvent,
    -- | CR 807.5b: the `events` groups an object on its stack caused, in Grand Melee only.
    stackCaused :: Set.Set EventGroup.EventGroup,
    -- | CR 117.5: how far the trigger scan has consumed the event log.
    scannedThrough :: Natural.Natural,
    -- | How far the state-based action check has consumed the event log (CR 704.5h, CR 903.9a).
    damageScannedThrough :: Natural.Natural,
    turnNumber :: Natural.Natural,
    -- | CR 500.7 / 103.1: the seat ordinary turn order resumes from; Nothing on an ordinary turn.
    turnAnchor :: Maybe PlayerId.PlayerId,
    -- | CR 500.7: the ExtraTurn.createdAt of the extra turn under way; Nothing on an ordinary turn.
    extraTurnUnderWay :: Maybe Timestamp.Timestamp,
    -- | CR 500.12: the game as this turn began, unforced until read; Nothing before its first step.
    asTurnBegan :: Maybe TurnOpening.TurnOpening,
    -- | CR 725.1: raised while an effect ending the turn unwinds, until CR 725.1d's cleanup.
    endTurnSignal :: EndTurnSignal.EndTurnSignal,
    -- | CR 121.1: the cards each player has drawn this turn, in order, by their ids in the hand.
    drawsThisTurn :: Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId),
    -- | CR 508.1a-d: the creatures that could have been declared as attackers this turn.
    couldAttackThisTurn :: Set.Set ObjectId.ObjectId,
    -- | CR 111.1 / 614.1a: who would have created a token this turn, whether or not any was.
    wouldCreateTokens :: Set.Set PlayerId.PlayerId,
    -- | CR 121.2 / 614.1a: who would have drawn a card this turn, and which draw, drawn or not.
    wouldDraw :: Set.Set (PlayerId.PlayerId, DrawKind.DrawKind),
    -- | Knight of Lost Causes: who was way behind an opponent at some point this turn.
    wayBehind :: Set.Set PlayerId.PlayerId,
    -- | CR 405.1: the most the stack held at once this turn, as Parun.Engine.HighMark counts it.
    mostOnStack :: Natural.Natural,
    -- | CR 602.5b: how often each object's abilities were activated this turn (TimesEachTurn).
    --
    -- Keyed by the ability as printed (CR 612.1), and counted for its
    -- identically worded twins (CR 602.5c).
    activatedThisTurn :: Map.Map ObjectId.ObjectId (Map.Map (Acquisition.Acquisition, ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) Natural.Natural),
    -- | CR 602.2: every activated ability begun this turn, oldest first.
    --
    -- A new reader owes its construct's arm in
    -- Parun.Engine.Interchangeable.Mentions (HistoryRead.Activations).
    activationsThisTurn :: Seq.Seq PastActivation.PastActivation,
    -- | CR 601.3: the once-each-turn permissions used this turn, by a cast or a land play.
    --
    -- Keyed by the object granting the permission, the acquisition it came with
    -- (docs/decisions/an-ability-copied-again-is-a-new-ability-for-what-is-remembered-of-it.md)
    -- and the permission itself, each with its own budget, which survives a
    -- change of control
    -- (docs/decisions/whether-a-once-each-turn-permission-is-fresh-for-a-new-controller.md).
    --
    -- The permission is held by value, so a mid-turn word swap in its own
    -- filter (CR 612.1) would lose the spent budget; no card reaches that.
    castPermissionsUsedThisTurn :: Map.Map ObjectId.ObjectId (Set.Set (Acquisition.Acquisition, CastFromZone.CastFromZone)),
    -- | CR 706.2: the once-each-turn die-roll modifiers taken, keyed as the permissions above.
    rollModifiersUsedThisTurn :: Map.Map ObjectId.ObjectId (Set.Set (Acquisition.Acquisition, ModifiedRoll.ModifiedRoll)),
    -- | CR 118.9: the once-each-turn free-cast grants used, keyed as castPermissionsUsedThisTurn.
    freeCastsUsedThisTurn :: Map.Map ObjectId.ObjectId (Set.Set (Acquisition.Acquisition, FreeCast.FreeCast)),
    -- | CR 601.3: the once-each-turn play-as-copy permissions used, keyed as castPermissionsUsedThisTurn.
    playsAsCopyUsedThisTurn :: Map.Map ObjectId.ObjectId (Set.Set (Acquisition.Acquisition, PlayAsCopy.PlayAsCopy)),
    -- | CR 603.2h: this turn's resolutions whose "Do this only once each turn" was taken.
    instructionsTakenThisTurn :: Seq.Seq AbilityTriggered.AbilityTriggered,
    -- | CR 706.1: each roll instruction an ability carried out this turn, in order, per roller.
    rollsThisTurn :: Seq.Seq PastRoll.PastRoll,
    -- | CR 607.2e: the numbers a static ability noted for each object this turn, by acquisition.
    notedThisTurn :: Map.Map ObjectId.ObjectId (Set.Set (Acquisition.Acquisition, Integer)),
    -- | CR 807.4b: where this turn picks up when next worked; AtStepStart outside Grand Melee.
    turnResume :: TurnResume.TurnResume,
    -- | CR 733.3 / 807.4b: the open window's trail, or between windows what can be repeated.
    loopTrail :: LoopTrail.LoopTrail
  }
  deriving (Eq, Ord, Show)
