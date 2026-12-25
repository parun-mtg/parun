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
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpenSearch as OpenSearch
import qualified Parun.Types.OwedDraw as OwedDraw
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.ThrownBeside as ThrownBeside

-- | What is meaningful only while something resolves, enters, is announced or
-- is checked, held whole as GameState.scratch: each field is empty, Nothing or
-- False at every priority window. Its fields open and close on different
-- windows, so each keeps its own emptiness rather than the record being one
-- Maybe. Parun.Engine.Setup's restartGame (CR 728.1) and subgameStateFrom (CR
-- 730.2) begin it again.
data Scratch = MkScratch
  { -- | CR 613.7m: the arrivals of the CR 608.2f action under way, ordered when
    -- it ends (Event.together). Nothing outside one.
    enteringTogether :: !(Maybe EnteringTogether.EnteringTogether),
    -- | CR 401.4 / 404.3: the redirected library arrivals and the graveyard
    -- arrivals of the Event.arrivingTogether scope under way, arranged by their
    -- owners when it ends. Nothing outside one.
    arrivals :: !(Maybe (Seq.Seq Arrival.Arrival)),
    -- | CR 121.7: the draws replacements put in place of parts of the event
    -- under way (Event.holdingDraws), made once the rest of it has happened.
    -- Nothing outside one.
    owedDraws :: !(Maybe (Seq.Seq OwedDraw.OwedDraw)),
    -- | CR 118.12: the instructions running are the "[do something]" a later
    -- clause's "If [a player] does" reads, so a cost paid on resolution rather
    -- than an effect (Event.payingOnResolution). False outside one.
    payingOnResolution :: !Bool,
    -- | CR 609.1: the spell or ability whose effect is being
    -- performed (Event.causedBy), which Moved, Discarded and a life change
    -- record as their cause. Nothing outside one, and inside a cost's payment outside a
    -- resolution (Parun.Engine.Cost.payComponent).
    causing :: !(Maybe Cause.Cause),
    -- | CR 601.2h / 602.2b: the spell or ability whose cost is being paid
    -- (Event.payingFor), which `causing` leaves out and a life change or draw
    -- in its cost takes as its cause (Parun.Engine.Game.gainOrDrawCause). Nothing
    -- outside such a payment.
    payingFor :: !(Maybe Cause.Cause),
    -- | CR 701.8a / 701.21a / 701.25a: the object a destruction, sacrifice or
    -- surveil is moving, and which of them (Parun.Engine.Event.Core.removing),
    -- which Moved.removal records. Nothing outside one.
    removing :: !(Maybe (ObjectId.ObjectId, Removal.Removal)),
    -- | CR 616.1 and Lich's Mirror's ruling: the objects a state-based action
    -- check moves, keyed to the source of the replacement whose effects run in
    -- place of a loss in that check, or to Nothing once kept for the check. A
    -- move those effects make of one asks its controller which of the two
    -- happens (Event.contestedKept). Empty outside that window.
    contested :: !(Map.Map ObjectId.ObjectId (Maybe ObjectId.ObjectId)),
    -- | The amount bindings read outside any object's environment: CR 615.5's
    -- prevention rider, its recipient possibly being a player, a damage
    -- rewrite's replaced amount, and what a mana ability's cost paid (CR
    -- 605.3b). Empty at every priority window.
    ambientAmounts :: !(Map.Map SlotName.SlotName Integer),
    -- | CR 113.6 / 614.12: the permanents entering beside the one whose entry
    -- loop is running -- materialized but not yet entered, so their static
    -- abilities do not function. Never holds the loop's own subject;
    -- Parun.Engine.Projection.viewAsEntering's copy adds the OUTER loops'
    -- subjects while it reads the inner one. Also held
    -- while the subject's as-enters effects run
    -- (Parun.Engine.Resolve.Effect.runEntryEffect), and a resolution's
    -- battlefield sweep skips it. Empty at every priority window.
    enteringBeside :: !(Set.Set ObjectId.ObjectId),
    -- | CR 614.12: the subject of every entry loop currently running,
    -- materialized but not entered, with the zone it left, if any; with
    -- `enteringBeside`, what Parun.Engine.Projection.boardAsEntering subtracts.
    -- Empty at every priority window.
    enteringSubjects :: !(Map.Map ObjectId.ObjectId (Maybe EntryOrigin.EntryOrigin)),
    -- | CR 110.2a: who is putting each subject of `enteringSubjects` onto the
    -- battlefield (Holder.Putter), held for the same span. Empty at every
    -- priority window.
    enteringPutters :: !(Map.Map ObjectId.ObjectId PlayerId.PlayerId),
    -- | CR 110.2a: the player the door under way is putting its object onto
    -- the battlefield by, where it enters under somebody else -- a search
    -- putting its find under another player's control, a return under its
    -- owner's. Nothing otherwise, which is at every priority window.
    putting :: !(Maybe PlayerId.PlayerId),
    -- | CR 400.7d: the spell each entering permanent is becoming as it
    -- resolves, which a count its entry makes reads the cast off before the
    -- move is logged (Quantity.Convokers). Empty at every priority window.
    enteringSpells :: !(Map.Map ObjectId.ObjectId ObjectId.ObjectId),
    -- | CR 614.12 / 608.2f: the zone each member moved so far in the
    -- Event.arrivingTogether scope under way left, whether it entered or went
    -- elsewhere instead (CR 614.6), so a later member's entry still counts it
    -- there (Parun.Engine.Projection.boardAsEntering). Empty outside one.
    enteredFrom :: !(Map.Map ObjectId.ObjectId EntryOrigin.EntryOrigin),
    -- | CR 614.12b: the members of a CR 608.2f move onto the battlefield that
    -- have not yet been moved, each with the player it will enter under, which
    -- the one-at-a-time funnel would otherwise hide from an earlier member's
    -- entry choice. Empty at every priority window.
    enteringPending :: !(Map.Map ObjectId.ObjectId PlayerId.PlayerId),
    -- | CR 614.13a: the first object id minted in the outermost
    -- Parun.Engine.Event.Record.amongPending scope under way; a card in a graveyard
    -- at or past it changed zones during the batch's entry. Nothing at every
    -- priority window.
    enteringSince :: !(Maybe ObjectId.ObjectId),
    -- | CR 616.1 / 608.2f: inside Parun.Engine.Event.Create.enteringAtOnce, the lots
    -- of tokens or conjured cards each creation of the action has minted and not
    -- yet entered, in creation order. Nothing outside one, and at every priority window.
    deferredLots :: !(Maybe (Seq.Seq DeferredLot.DeferredLot)),
    -- | CR 614.3: the one-use floating replacements applied in the
    -- Event.arrivingTogether scope or damage batch under way, held standing
    -- until it ends, since what it does at once is one event
    -- (Parun.Engine.Replacement.holdUse). Empty outside one.
    heldUses :: !(Set.Set FloatingCandidate.FloatingCandidate),
    -- | CR 614.1a: while a land play is moving its card, the pre-move ids whose
    -- entry an EntryRewrite.PayToEnter turned into the graveyard -- the
    -- land was still played (CR 305.1). Nothing when no play is listening,
    -- which is at every priority window.
    refusedEntries :: !(Maybe (Set.Set ObjectId.ObjectId)),
    -- | CR 614.1c: the counters each entering permanent is so far going to
    -- enter with, by the player putting them -- Nothing for CR 122.6a's
    -- default, the object's controller, and Just for a player the effect names
    -- (CR 702.104a's opponent) -- pending until runEntry flushes them onto the
    -- object. Empty outside an entry.
    enteringCounters :: !(Map.Map ObjectId.ObjectId (Map.Map (Maybe PlayerId.PlayerId) (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))),
    -- | CR 707.9e: the share of each entering permanent's enteringCounters that
    -- the copy effect applied to it last placed as its exception, which a later
    -- copy effect on the same entry takes back. Always CR 122.6a's default
    -- putter's share. Empty outside an entry.
    copyExceptionCounters :: !(Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)),
    -- | CR 121.8: Nothing unless a spell is being cast or an ability activated
    -- (Parun.Engine.Event.Caused.announcing); then the cards drawn since it began,
    -- each kept face down in its hand with no characteristics, keyed to the
    -- ordinal GameEvent.Drew stamped on its draw.
    keptFaceDown :: !(Maybe (Map.Map ObjectId.ObjectId Natural.Natural)),
    -- | CR 401.5: Nothing unless a spell is being cast or an ability activated
    -- (Parun.Engine.Event.Caused.announcing); then each library's top card as it
    -- began, the only one that stays shown until it ends (Game.shownTop).
    announcedTops :: !(Maybe (Map.Map PlayerId.PlayerId ObjectId.ObjectId)),
    -- | CR 401.5: Nothing unless a player is taking a special action
    -- (Parun.Engine.Event.Caused.takingSpecialAction); then each library's top card
    -- as it began, the only one that stays shown until it ends
    -- (Game.shownTop). Apart from announcedTops, whose window a mana ability
    -- activated during the action opens and closes inside this one.
    actionTops :: !(Maybe (Map.Map PlayerId.PlayerId ObjectId.ObjectId)),
    -- | CR 101.4b: Nothing outside a Parun.Types.ForEach loop; inside one, the
    -- permanents each ChoosePermanents or PlayerSacrifices of it has picked so
    -- far, beside who picked them, and what the earlier payers of its offers
    -- took or chose (Parun.Engine.Resolve.Common.announcing), which a later pick's prompt carries where its chooser may
    -- know them (Parun.Engine.Resolve.Common.earlierPicks).
    loopPicks :: !(Maybe (Seq.Seq LoopPick.LoopPick)),
    -- | CR 608.2d: the names of the enclosing Parun.Types.ForEach loops whose
    -- members a player chose, while their bodies run, so a target the body
    -- states by that name is a player's choice (BecameTarget.chosen).
    -- Empty at every priority window.
    choosingLoops :: !(Set.Set SlotName.SlotName),
    -- | CR 608.2f: Nothing outside a loop's pass whose action happens for all its
    -- members together; inside one, what they have put toward it so far
    -- (Parun.Engine.Resolve.Common.poolFor).
    loopPool :: !(Maybe LoopPool.LoopPool),
    -- | CR 706.2 / 705.1: what the die whose modification step is open, or the
    -- coin just flipped, came up, while Parun.Engine.Resolve.Effect offers to
    -- throw it again; Nothing otherwise.
    throwing :: !(Maybe ThrowResult.ThrowResult),
    -- | CR 706.2b: whether an ability activated inside that window asked for
    -- the die to be rerolled or the coin reflipped (Goblin Bookie).
    rethrowRequested :: !Bool,
    -- | CR 608.2f: the other throws of the instruction being settled, as they
    -- stand, which a question over one of its throws shows beside it
    -- (Parun.Engine.Throwing). Empty outside one.
    thrownBeside :: !(Seq.Seq ThrownBeside.ThrownBeside),
    -- | CR 608.2d: the object or player the coin or die a question is over is
    -- thrown for (Rakdos, the Showstopper's "flip a coin for each creature"),
    -- where the prompt doesn't carry it (Parun.Engine.Throwing.throwingFor).
    -- Nothing for a throw for nothing in particular, and outside one.
    thrownFor :: !(Maybe Recipient.Recipient),
    -- | CR 706.2b: the Die creatures whose reroll is being thrown, which no
    -- ability activated inside that throw may choose to reroll
    -- (Parun.Engine.Resolve.Arms.Damage.rerollShownDie).
    rerolling :: !(Set.Set ObjectId.ObjectId),
    -- | CR 608.2c / 608.2e: the libraries a search found from, or a redirect
    -- shuffled an entry into (Event.shuffleForEntry), while an event was open,
    -- shuffled once it closes
    -- (Parun.Engine.Resolve.Common.runPendingShuffles), each beside the spell or
    -- ability it is an effect of (CR 609.1). Empty at every priority window.
    pendingShuffles :: !(Seq.Seq (Maybe Cause.Cause, PlayerId.PlayerId)),
    -- | CR 701.23h: the searches of libraries this resolution has made, each
    -- dropped as its library is shuffled. Empty at every priority window.
    openSearches :: !(Seq.Seq OpenSearch.OpenSearch),
    -- | CR 602.2: the activations under way, innermost first, as each will be
    -- recorded once activated (Parun.Engine.Event.Caused.activating), which
    -- Moved.whileActivating records. Empty outside one. A mana ability's is
    -- not pushed: LeavesTrigger.whileActivating names a CR 702 keyword, and
    -- none is a mana ability.
    activating :: ![AbilityWasActivated.AbilityWasActivated],
    -- | CR 601.2: the spells being cast, innermost first, each with its caster
    -- (Parun.Engine.Event.Caused.casting), which PermanentWasSacrificed.whileCasting
    -- records. Empty outside a cast.
    casting :: ![(PlayerId.PlayerId, ObjectId.ObjectId)],
    -- | CR 608.2g: the spells of `casting` an effect makes their caster cast,
    -- which offer no withdrawal (Parun.Play.Protocol.withdrawalOf). Empty
    -- outside such a cast.
    mustCast :: !(Set.Set ObjectId.ObjectId),
    -- | CR 607.5: the acquisition each source's abilities had as the effects a
    -- replacement it generated began to run (Parun.Engine.Resolve.Effect's
    -- runDamageRewriteEffect), which those effects read its links under
    -- (Parun.Engine.Game.readingAcquisition) though one of them makes it a
    -- copy (Olag, Ludevic's Hubris). Empty outside such a drain.
    replacementAcquisitions :: !(Map.Map ObjectId.ObjectId Acquisition.Acquisition),
    -- | CR 609.1 / 614.1a: keyed to the source of the replacement whose queued
    -- effects are running (Parun.Engine.Resolve.Effect's
    -- runDamageRewriteEffect), the cause of the event they substitute for
    -- (PendingReplacementEffect.replaced), which a life gain, loss or draw they
    -- make takes (Parun.Engine.Game.gainOrDrawCause). Empty outside such a drain.
    substituting :: !(Map.Map ObjectId.ObjectId Cause.Cause),
    -- | CR 614.5: while a replacement's queued effects run (Parun.Engine.Resolve.Effect's
    -- runDamageRewriteEffect), the rows that had their opportunity at the event
    -- they replace (PendingReplacementEffect.spent), which no event they make is
    -- offered (Parun.Engine.Event.Step.freshCandidates). Empty outside such a drain.
    spentReplacements :: !(Set.Set CandidateId.CandidateId),
    -- | CR 603.8 / 614.1a: how many Event.simultaneously brackets surround the
    -- effects that replaced a loss in a state-based action check
    -- (Parun.Engine.Sba.checkOnce), whose instructions are followed in order
    -- within them, so Parun.Engine.Event.Trigger.holdBoard reads the board after
    -- each. Zero outside those effects.
    bracketsAroundReplacement :: !Natural.Natural
  }
  deriving (Eq, Ord, Show)
