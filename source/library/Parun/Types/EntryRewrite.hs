{-# LANGUAGE Safe #-}

module Parun.Types.EntryRewrite where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryFlip as EntryFlip
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1c-d: how an entry replacement modifies the entry.
--
-- AsCopy, ChoiceOf, ChoiceByCoinFlip, NameIt and ActOnPermanents's size write into
-- the object's copiable snapshot (CR 707.2, CR 707.9b). A copied "as [this] enters"
-- ability takes effect (CR 707.5).
--
-- ActOnPermanents, ExileFromGraveyard, OrTapped's life price, PayAnyLife and
-- PayToEnter spend something. Each is paid inside the entry loop that made it,
-- so the next member of a batch cannot choose what an earlier one already spent
-- (CR 614.13a). Only PayToEnter's fixed sacrifice can be left owing what it
-- cannot pay, so its arm carries CR 614.12b's forward check
-- (Parun.Engine.Event.Core).
data EntryRewrite ability effect
  = -- | CR 707.5 / 614.1c: the permanent may or must enter as a copy, with CR 707.9's exceptions.
    AsCopy (AsCopy.AsCopy ability effect)
  | -- | CR 208.2b / 614.1c: its controller chooses one of these options, unasked at one.
    ChoiceOf [EntryOption.EntryOption ability]
  | -- | CR 614.1c / 705.2: one of two such options, picked by a winnerless coin flip.
    ChoiceByCoinFlip (EntryFlip.EntryFlip ability)
  | -- | CR 614.1c: a player in this relation, picked by the controller, chooses this quality.
    ChooseQuality PlayerRelation.PlayerRelation (ChosenQuality.ChosenQuality Keyword.Keyword)
  | -- | CR 614.1c / 607.2d: the controller chooses a player in this relation, secretly for True.
    --
    -- Never an earlier choice's player. Written to ObjectChoices.players at the
    -- ordinal, replacing it and every later one.
    --
    -- Unprinted: a later choice in secret, which Parun.Codec.EntryRewrite spells no tag for.
    ChoosePlayer ChoiceOrdinal.ChoiceOrdinal PlayerRelation.PlayerRelation Bool
  | -- | CR 614.1c / 201.4a: the controller and one opponent each choose a name matching the Filter.
    --
    -- The Filter is only carried to the prompt;
    -- Parun.Interpreter.policingCardNames judges the answers.
    ChooseCardNames (Filter.Filter Keyword.Keyword)
  | -- | CR 614.1c: its controller names it, in up to this many letters (Naming Screen).
    NameIt Natural.Natural
  | -- | CR 614.1c: enters with counters, printed or minted (CR 306.5b, 310.4b, 715.3a).
    WithCounters WithCounters.WithCounters
  | -- | CR 614.1c: enters with counters of kinds its controller picks.
    ChoiceOfCounters ChoiceOfCounters.ChoiceOfCounters
  | -- | CR 614.1c / 122.1: enters with a counter of each kind found among matching permanents.
    WithCounterOfEachKind (Filter.Filter Keyword.Keyword)
  | -- | CR 614.1c: enters with keywords, abilities or creature types, and counters, as one row.
    --
    -- The grant is a stored CR 611.2 continuous effect lasting the rest of the
    -- game, never part of the copiable snapshot (CR 707.2;
    -- data/scenarios/replacement/cr-707-2-a-token-copy-of-the-kicked-squadron-has-neither-the-flying-nor-the-coun.json).
    --
    -- (data/scenarios/replacement/cr-614-1c-kicked-with-1-b-degavolver-enters-with-pay-3-life-regenerate-this-creature-and-u.json;
    -- data/scenarios/master-biomancer-other-creatures-enter-with-counters-equal-to-its-power-and-as-mutants.json)
    EntersWith (EntersWith.EntersWith ability)
  | -- | CR 616.1b: enters under a player in this relation, chosen by the source's controller.
    UnderControlOf PlayerRelation.PlayerRelation
  | -- | CR 614.1c / 614.13a: sacrifice permanents or remove their counters, for counters or a size.
    ActOnPermanents ActOnPermanents.ActOnPermanents
  | -- | CR 614.1a / 614.12: pay a fixed sacrifice or discard, or go to the graveyard instead.
    PayToEnter PayToEnter.PayToEnter
  | -- | CR 614.1c / 614.13: exile cards out of a graveyard, linked to it by CR 614.14.
    ExileFromGraveyard ExileFromGraveyard.ExileFromGraveyard
  | -- | CR 614.1c / 301.5e: enters attached to a matching permanent its controller chooses.
    EntersAttachedTo (Filter.Filter Keyword.Keyword)
  | -- | It becomes part of a matching permanent its controller chooses, in place of entering (S.N.O.T.).
    MergeInto (Filter.Filter Keyword.Keyword)
  | -- | CR 702.136a: riot, minted from the projection.
    Riot
  | -- | CR 702.155b / 715.3b: read ahead, which replaces CR 715.3a's lore counter ability.
    ReadAhead
  | -- | CR 702.98a: unleash's first static ability, minted from the projection.
    Unleash
  | -- | CR 614.1c: to the left or right of the row's source, as its controller chooses.
    ChooseSide
  | -- | CR 702.44a: sunburst, its number (CR 702.44b) and counter kind read off the entrant.
    Sunburst
  | -- | CR 702.43a / 702.44c: Modular--Sunburst's entry, +1/+1 counters whatever its card types.
    ModularSunburst
  | -- | CR 702.54a: bloodthirst N, or CR 702.54b's "bloodthirst X" for Nothing.
    Bloodthirst (Maybe Natural.Natural)
  | -- | CR 614.1c / 702.38a: reveal any number of matching cards from hand for +1/+1 counters.
    RevealAnyNumber RevealAnyNumber.RevealAnyNumber
  | -- | CR 702.104a: tribute N; ask Object.tributePaid, never the counters (CR 702.104b).
    Tribute Natural.Natural
  | -- | CR 702.150a: compleated, for this many Phyrexian symbols life was paid for (CR 118.13a).
    Compleated Natural.Natural
  | -- | CR 614.1d / 110.5b: enters with this tap status.
    EntersTapState TapState.TapState
  | -- | CR 723.3a / 614.1d: "This creature enters prepared".
    Prepared
  | -- | CR 614.1a / 508.4: enters attacking, its controller choosing what it attacks.
    EntersAttacking
  | -- | CR 614.1c: pay the price or enter tapped, or pay it for counters.
    OrTapped OrTapped.OrTapped
  | -- | CR 614.1c / 119.4: pay any life up to the Quantity, into ObjectChoices.number (CR 607.2g).
    PayAnyLife (Maybe Quantity.Quantity)
  | -- | CR 702.145b: daybound's entering transformed, ranked its own CR 616.1d bucket.
    --
    -- Collected on every entry and not only the stack's (Parun.MeldSpec's
    -- "entered with its back face up is still not one").
    EntersTransformed
  | -- | CR 614.1c: one replacement's rewrites in order; True lets its controller decline them all.
    InOrder Bool (NonEmpty.NonEmpty (EntryRewrite ability effect))
  | -- | CR 614.1c / 614.1a: run these effects as it enters or once it has, as the EntryRun says.
    RunEffects EntryRun.EntryRun (Seq.Seq effect)
  deriving (Eq, Ord, Show)
