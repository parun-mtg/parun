{-# LANGUAGE Safe #-}

module Parun.Types.Scratch where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Arrival as Arrival
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DeferredLot as DeferredLot
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.EntryOrigin as EntryOrigin
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LoopPick as LoopPick
import qualified Parun.Types.LoopPool as LoopPool
import qualified Parun.Types.ManaFrame as ManaFrame
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpenSearch as OpenSearch
import qualified Parun.Types.OpenThrow as OpenThrow
import qualified Parun.Types.OwedDraw as OwedDraw
import qualified Parun.Types.OwedLoyalty as OwedLoyalty
import qualified Parun.Types.PlaySubgame as PlaySubgame
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.RollCause as RollCause
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.ThrownBeside as ThrownBeside

-- | What is meaningful only while something resolves, enters, is announced or
-- is checked: each field is empty, Nothing or False at every priority window,
-- and opens and closes on a window of its own.
data Scratch = MkScratch
  { -- | CR 613.7m: the arrivals of the CR 608.2f action under way, ordered when it ends.
    enteringTogether :: !(Maybe EnteringTogether.EnteringTogether),
    -- | CR 401.4 / 404.3: redirected library arrivals and graveyard arrivals still to be arranged.
    arrivals :: !(Maybe (Seq.Seq Arrival.Arrival)),
    -- | CR 121.7: draws put in place of parts of the event under way, made after the rest of it.
    owedDraws :: !(Maybe (Seq.Seq OwedDraw.OwedDraw)),
    -- | CR 118.12: whether what is running is a cost a later "If [a player] does" reads.
    payingOnResolution :: !Bool,
    -- | CR 609.1: what the running effect is of; Nothing in a cost paid outside a resolution.
    causing :: !(Maybe Cause.Cause),
    -- | CR 601.2h / 602.2b: the spell or ability whose cost is being paid, not in `causing`.
    payingFor :: !(Maybe Cause.Cause),
    -- | CR 706.1: what a die rolled now is rolled for, as Parun.Types.DieResult's `cause` records it.
    rollCause :: !(Maybe RollCause.RollCause),
    -- | CR 701.8a / 701.21a / 701.25a: the object a destruction, sacrifice or surveil is moving.
    removing :: !(Maybe (ObjectId.ObjectId, Removal.Removal)),
    -- | CR 616.1: what a state-based check moves, by the source contesting it; Nothing if kept.
    contested :: !(Map.Map ObjectId.ObjectId (Maybe ObjectId.ObjectId)),
    -- | Amount bindings read outside any object's environment (CR 605.3b, 615.5).
    ambientAmounts :: !(Map.Map SlotName.SlotName Integer),
    -- | CR 113.6 / 614.12: what enters beside the loop's subject, never it, abilities still off.
    enteringBeside :: !(Set.Set ObjectId.ObjectId),
    -- | CR 614.12: every running entry loop's subject, not yet entered, by the zone it left.
    enteringSubjects :: !(Map.Map ObjectId.ObjectId (Maybe EntryOrigin.EntryOrigin)),
    -- | CR 110.2a: who is putting each of `enteringSubjects` onto the battlefield.
    enteringPutters :: !(Map.Map ObjectId.ObjectId PlayerId.PlayerId),
    -- | CR 110.2a: who is putting an object onto the battlefield under somebody else's control.
    putting :: !(Maybe PlayerId.PlayerId),
    -- | EntryRewrite.MergeInto: the permanent each running entry loop's subject joins in place of entering.
    merging :: !(Map.Map ObjectId.ObjectId ObjectId.ObjectId),
    -- | CR 400.7d: the spell each entering permanent is becoming, read before the move is logged.
    enteringSpells :: !(Map.Map ObjectId.ObjectId ObjectId.ObjectId),
    -- | CR 614.12 / 608.2f: the zone each member moved so far in the scope left, entered or not.
    enteredFrom :: !(Map.Map ObjectId.ObjectId EntryOrigin.EntryOrigin),
    -- | CR 614.12b: members of a CR 608.2f entry not yet moved, by whom each will enter under.
    enteringPending :: !(Map.Map ObjectId.ObjectId PlayerId.PlayerId),
    -- | CR 614.13a: the first id minted in the batch's entry; a card at or past it moved in it.
    enteringSince :: !(Maybe ObjectId.ObjectId),
    -- | CR 616.1 / 608.2f: the lots minted and not yet entered, in creation order.
    deferredLots :: !(Maybe (Seq.Seq DeferredLot.DeferredLot)),
    -- | CR 614.3: one-use replacements applied in the scope under way, standing until it ends.
    heldUses :: !(Set.Set FloatingCandidate.FloatingCandidate),
    -- | CR 614.1a: pre-move ids of lands whose play a replacement binned, still played (CR 305.1).
    refusedEntries :: !(Maybe (Set.Set ObjectId.ObjectId)),
    -- | CR 614.1c: the counters each will enter with, by putter; Nothing is CR 122.6a's default.
    enteringCounters :: !(Map.Map ObjectId.ObjectId (Map.Map (Maybe PlayerId.PlayerId) (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))),
    -- | CR 707.9e: what of enteringCounters the last copy effect placed, for a later to undo.
    copyExceptionCounters :: !(Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)),
    -- | Loyalty gained or lost by a count of permanents, those still to be created or sacrificed.
    owedLoyalty :: !(Seq.Seq OwedLoyalty.OwedLoyalty),
    -- | CR 121.8: cards drawn since an announcement began, kept face down, by draw ordinal.
    keptFaceDown :: !(Maybe (Map.Map ObjectId.ObjectId Natural.Natural)),
    -- | CR 401.5: each library's top card as an announcement began, alone shown until it ends.
    announcedTops :: !(Maybe (Map.Map PlayerId.PlayerId ObjectId.ObjectId)),
    -- | CR 401.5: the same for a special action; apart, as an announcement can nest inside one.
    actionTops :: !(Maybe (Map.Map PlayerId.PlayerId ObjectId.ObjectId)),
    -- | CR 101.4b: what each pick in a Parun.Types.ForEach loop has taken so far, and whose.
    loopPicks :: !(Maybe (Seq.Seq LoopPick.LoopPick)),
    -- | CR 608.2d: the names of the enclosing ForEach loops whose members a player chose.
    choosingLoops :: !(Set.Set SlotName.SlotName),
    -- | CR 608.2f: what a loop's members acting all together have put toward their action so far.
    loopPool :: !(Maybe LoopPool.LoopPool),
    -- | CR 706.2b / 705.1: the dice and coins an ability may throw again, innermost first.
    throwing :: ![OpenThrow.OpenThrow],
    -- | CR 608.2f: the other throws of the instruction being settled, as they stand.
    thrownBeside :: !(Seq.Seq ThrownBeside.ThrownBeside),
    -- | CR 608.2d: what the asked-about coin or die is thrown for; Nothing for no one thing.
    thrownFor :: !(Maybe Recipient.Recipient),
    -- | CR 706.2b: the Die creatures being rerolled, each rerolled again only through `throwing`.
    rerolling :: !(Set.Set ObjectId.ObjectId),
    -- | CR 730.2: how the subgame being played was told to begin, and the object resolving that.
    subgame :: !(Maybe (ObjectId.ObjectId, PlaySubgame.PlaySubgame)),
    -- | CR 608.2c / 608.2e: libraries to shuffle once the open event closes, by cause (CR 609.1).
    pendingShuffles :: !(Seq.Seq (Maybe Cause.Cause, PlayerId.PlayerId)),
    -- | CR 701.23h: this resolution's library searches, each dropped as its library is shuffled.
    openSearches :: !(Seq.Seq OpenSearch.OpenSearch),
    -- | CR 602.2: the activations under way, innermost first; a mana ability's is not pushed.
    activating :: ![AbilityWasActivated.AbilityWasActivated],
    -- | CR 601.2: the spells being cast, innermost first, each with its caster.
    casting :: ![(PlayerId.PlayerId, ObjectId.ObjectId)],
    -- | CR 608.2g: spells of `casting` an effect makes their caster cast, with no withdrawal.
    mustCast :: !(Set.Set ObjectId.ObjectId),
    -- | CR 601.2c / 608.2g: the only objects an offered cast may target; Nothing leaves it free.
    offeredTargets :: !(Maybe (Set.Set ObjectId.ObjectId)),
    -- | CR 607.5: the acquisition a source's links are read under as its replacement's effects run.
    replacementAcquisitions :: !(Map.Map ObjectId.ObjectId Acquisition.Acquisition),
    -- | CR 609.1 / 614.1a: the cause of the event a source's queued effects substitute for.
    substituting :: !(Map.Map ObjectId.ObjectId Cause.Cause),
    -- | CR 614.5: rows spent on the replaced event, not offered the events its effects make.
    spentReplacements :: !(Set.Set CandidateId.CandidateId),
    -- | CR 603.8 / 614.1a: how many simultaneity brackets surround a replaced loss's effects.
    bracketsAroundReplacement :: !Natural.Natural,
    -- | CR 106.3 / 119.3: the spell or ability under way, innermost; Nothing if no card asks.
    manaFrame :: !(Maybe ManaFrame.ManaFrame)
  }
  deriving (Eq, Ord, Show)
