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

-- | CR 614.1c-d: how an entry replacement modifies the entry. Each arm names its
-- own producer below.
--
-- AsCopy, ChoiceOf, ChoiceByCoinFlip and ActOnPermanents's size write into the
-- object's COPIABLE snapshot, which is what makes CR 707.2 fall out with no further machinery -- and CR 707.9b puts
-- AsCopy's exceptions in the same place, since the excepted value "becomes part
-- of the copiable values of the copy". CR 707.5's second half is
-- load-bearing here too: a copied "as [this] enters" ability takes effect, so a
-- Clone of a Primal Plasma runs the COPIED choice rather than skipping it.
--
-- Parametric in the EFFECT, for the reason Parun.Types.DamageR gives: RunEffects
-- below carries a card's effects, and neither module may name the other. And in
-- the ABILITY for Parun.Types.CopyException's GainAbility, which AsCopy carries.
--
-- ActOnPermanents, ExileFromGraveyard, OrTapped's life price, PayAnyLife and
-- PayToEnter are the constructors whose choice SPENDS something. Each is paid inside the
-- entry loop that made it, so the next member of a batch cannot choose what an
-- earlier one already spent (CR 614.13a). The first four cannot be left owing
-- what they cannot pay; PayToEnter's fixed sacrifice can, so its arm carries
-- CR 614.12b's forward check -- Parun.Engine.Event.Core states it. CR 614.13a is a
-- separate exclusion and does NOT fall out with it --
-- Parun.Engine.Replacement.graveyardCandidates writes it.
data EntryRewrite ability effect
  = -- | CR 707.5 / 614.1c / Clone, Vesuva: "you may have this permanent enter as a
    -- copy of ...", the payload carrying which permanents the printed noun phrase
    -- admits, CR 707.9's exceptions, and CR 707.9e's additional counters;
    -- Metamorphic Alteration's choice of what its host is a copy of; and another
    -- permanent's mandatory one (Essence of the Wild).
    AsCopy (AsCopy.AsCopy ability effect)
  | -- | CR 208.2b / 614.1c / Primal Plasma, Displaced Dinosaurs: the controller
    -- chooses one of these entry options as it enters, unasked where there is one.
    ChoiceOf [EntryOption.EntryOption]
  | -- | CR 614.1c decided by CR 705.2's winnerless flip / Molten Sentry: the arm
    -- above's options, picked by a coin rather than by the controller.
    ChoiceByCoinFlip EntryFlip.EntryFlip
  | -- | CR 614.1c / Painter's Servant, Callous Oppressor: a player in this relation to the controller, picked by the controller, chooses this quality as this enters.
    ChooseQuality PlayerRelation.PlayerRelation (ChosenQuality.ChosenQuality Keyword.Keyword)
  | -- | CR 614.1c / 607.2d: the controller chooses a player in this relation to them, other than the earlier choices', written to ObjectChoices.players at the ordinal, replacing it and every later one (Stuffy Doll, Sower of Discord), in secret where the Bool says so (Guardian Archon).
    --
    -- Unprinted: a later choice in secret, which Parun.Codec.EntryRewrite spells no tag for.
    ChoosePlayer ChoiceOrdinal.ChoiceOrdinal PlayerRelation.PlayerRelation Bool
  | -- | CR 614.1c with CR 201.4a / Null Chamber: this object's controller and one
    -- opponent each choose a card name matching the Filter, both written to
    -- ObjectChoices.names.
    --
    -- The Filter is carried and passed to the prompt so the answerer can obey it;
    -- Parun.Interpreter.policingCardNames is what judges the answer.
    ChooseCardNames (Filter.Filter Keyword.Keyword)
  | -- | CR 614.1c / Barkhide Troll: "[This permanent] enters with ..." counters,
    -- printed or minted (CR 306.5b's loyalty, CR 310.4b's defense, CR 715.3a's
    -- lore counter).
    WithCounters WithCounters.WithCounters
  | -- | CR 614.1c / Boot Nipper, Grimdancer: "[This permanent] enters with your
    -- choice of ..." counters, its controller picking the kinds as it enters.
    ChoiceOfCounters ChoiceOfCounters.ChoiceOfCounters
  | -- | CR 614.1c / 122.1 / Blue, Loyal Raptor: "enters with a counter of that kind"
    -- for each kind of counter among the permanents matching the Filter.
    WithCounterOfEachKind (Filter.Filter Keyword.Keyword)
  | -- | CR 614.1c / Faerie Squadron: "[This permanent] enters with [counters] ...
    -- and with [keywords or quoted abilities]" or "as a [creature type]", one
    -- printed sentence as ONE row
    -- -- the counter half rides in the payload rather than in a WithCounters row
    -- beside it, which CR 616.1 would count as a second replacement effect and
    -- offer an order for.
    --
    -- Granted as a stored CR 611.2 continuous effect with CR 611.2a's
    -- rest-of-the-game duration, which is where riot's own grant lands and for
    -- its reason (Parun.Engine.Event's Riot arm states it). NOT into the copiable
    -- snapshot ChoiceOf writes, which would be a different rule: CR 707.2 makes
    -- an "as . . . enters" ability copiable only where it SETS POWER AND
    -- TOUGHNESS, and this clause sets neither, so a copy of the entered permanent
    -- does not have the keyword. data/scenarios/replacement's "CR 707.2 a token copy
    -- of the kicked Squadron has neither the flying nor the counters" is what
    -- proves the two apart.
    --
    -- A quoted ability rides the same payload and lands the same way, as a
    -- stored layer-6 grant (Degavolver's "with 'Pay 3 life: Regenerate this
    -- creature.'"); Parun.ReplacementSpec's Degavolver group proves it. A
    -- creature type does too, as a stored layer-4 one (Master Biomancer's "as a
    -- Mutant in addition to its other types"); the scenario
    -- master-biomancer-other-creatures-enter-with-counters-equal-to-its-power-and-as-mutants
    -- proves it.
    EntersWith (EntersWith.EntersWith ability)
  | -- | CR 616.1b: the object enters under the control of a player in this
    -- relation to the effect's source's controller, chosen by that controller
    -- and written to Object.enteredUnder -- You for Gather Specimens, Opponent
    -- for Captive Audience.
    UnderControlOf PlayerRelation.PlayerRelation
  | -- | CR 614.1c / 614.13a / Shimatsu the Bloodcloaked: sacrifice any number of
    -- permanents matching the Filter as this enters, or each of them (CR 614.1a,
    -- Sheltered Valley), or remove every counter from them (Sin, Unending
    -- Cataclysm). The count buys the counters the
    -- payload's CounterKind names, is read back through a
    -- characteristic-defining ability (Wood Elemental), or sets the entering
    -- permanent's size (Dracoplasm).
    --
    -- CR 702.82a's devour is this shape with a per-permanent multiplier, minted
    -- from the projection by Parun.Engine.Keyword.mintedReplacementsFor rather
    -- than written by a card.
    ActOnPermanents ActOnPermanents.ActOnPermanents
  | -- | CR 614.1a / 614.12 / Heart of Yavimaya, Mox Diamond: sacrifice permanents
    -- or discard cards, a fixed count, or be put into its owner's graveyard instead of entering.
    PayToEnter PayToEnter.PayToEnter
  | -- | CR 614.1c / 614.13 / Living Lore, Sutured Ghoul, Dermotaxi: exile cards
    -- out of a graveyard as this enters, linked to it by CR 614.14.
    ExileFromGraveyard ExileFromGraveyard.ExileFromGraveyard
  | -- | CR 614.1c / 301.5e / Grifter's Blade: as this enters, its controller
    -- chooses a permanent matching the Filter, and it enters attached to that
    -- permanent.
    EntersAttachedTo (Filter.Filter Keyword.Keyword)
  | -- | CR 702.136a via CR 614.1c: riot, minted from the projection rather than
    -- written by a card.
    Riot
  | -- | CR 702.155b / 715.3b via CR 614.1c: read ahead's pair of intrinsic
    -- abilities, minted by Parun.Engine.Saga.entryReplacementsOf because rule 715.3b
    -- REPLACES CR 715.3a's lore-counter ability rather than adding to it.
    ReadAhead
  | -- | CR 702.98a via CR 614.1c: unleash's first static ability, minted from the
    -- projection -- riot's arm with the declining half deleted.
    Unleash
  | -- | CR 702.44a via CR 614.1c: sunburst, minted from the projection -- riot's
    -- position with no prompt in it.
    --
    -- Nullary where Bloodthirst carries a count: rule 702.44a's number and its
    -- counter kind are both read off the ENTERING object -- the colors of mana
    -- spent (CR 702.44b) and whether it is entering as a creature -- and the mint
    -- is handed a keyword and a count, never a board. Parun.Engine.Event.Core reads
    -- both where the row applies.
    Sunburst
  | -- | CR 702.43a / 702.44c via CR 614.1c: Modular--Sunburst's entry, a +1/+1
    -- counter for each color of mana spent to cast it, whatever its card types.
    ModularSunburst
  | -- | CR 702.54a via CR 614.1c: bloodthirst N, minted from the projection, with
    -- Nothing standing for CR 702.54b's "bloodthirst X".
    Bloodthirst (Maybe Natural.Natural)
  | -- | CR 614.1c / 702.38a / Arsenal Thresher: reveal any number of matching
    -- cards from hand as this enters, for +1/+1 counters per card revealed.
    -- Amplify's row is minted from the projection (Parun.Engine.Keyword).
    RevealAnyNumber RevealAnyNumber.RevealAnyNumber
  | -- | CR 702.104a via CR 614.1c: tribute N, minted from the projection --
    -- Unleash's offer made to somebody else. The entering permanent's controller
    -- chooses an opponent (CR 702.104a), and THAT opponent decides whether the N
    -- counters go on -- the one arm here whose "may" is answered by somebody other
    -- than the entering permanent's controller.
    --
    -- The opponent's answer is stamped on Object.tributePaid rather than read back
    -- off the counters: CR 702.104b defines "tribute wasn't paid" by the DECISION,
    -- so a later counter-placing effect must not change the answer.
    Tribute Natural.Natural
  | -- | CR 702.150a via CR 614.1c: compleated, minted from the projection. The
    -- payload is the number of Phyrexian mana symbols life was paid for (CR
    -- 118.13a), rule 702.150a's "two" being the rule's own.
    Compleated Natural.Natural
  | -- | CR 614.1d / 110.5b / Zof Bloodbog, Spelunking: enters with this tap status.
    EntersTapState TapState.TapState
  | -- | CR 723.3a / 614.1d / Pompous Battlemage: "This creature enters prepared".
    Prepared
  | -- | CR 614.1a / 614.12 / 508.4 / Kira Nerys, Firebrand: enters attacking,
    -- its controller choosing what it attacks.
    EntersAttacking
  | -- | CR 614.1c / Razorgrass Field, Rustic Clachan: "you may [price]. If you
    -- don't, it enters tapped" -- the arm above's rewrite with a price on
    -- avoiding it, or on counters it buys (Dragon's Disciple).
    OrTapped OrTapped.OrTapped
  | -- | CR 614.1c / 119.4 / 607.2g / Phyrexian Processor: pay any amount of
    -- life as this enters, at most the Quantity (Nameless Race), written to
    -- ObjectChoices.number.
    PayAnyLife (Maybe Quantity.Quantity)
  | -- | CR 702.145b via CR 614.1d: daybound's static ability making a permanent
    -- enter transformed, ranked its own CR 616.1d bucket. Collected on every entry
    -- and not only the stack's, which is what lets Parun.MeldSpec's "CR 701.27h a
    -- melded permanent that entered with its back face up is still not one" reach
    -- it from exile.
    EntersTransformed
  | -- | CR 614.1c / Multiversal Passage: one ability's several entry rewrites
    -- ("choose a basic land type. Then you may pay 2 life"), applied in printed
    -- order as ONE replacement effect, so the first cannot remove the rest. True
    -- where the controller may decline them all (Mariposa Military Base, The Mimeoplasm).
    InOrder Bool (NonEmpty.NonEmpty (EntryRewrite ability effect))
  | -- | CR 614.1c / Monstrous War-Leech: "As [this permanent] enters, [do
    -- something]", or CR 614.1a / Land Equilibrium: "instead puts [it] onto the
    -- battlefield then [does something]" -- the one arm that RUNS effects, in
    -- printed order, through StoredEffects.pendingEntryEffects, which
    -- Parun.Engine.Resolve.Effect.runEntryEffects drains: as the rewrite applies
    -- for EntryRun.AsEnters (CR 616.1f), after the entry for the other.
    RunEffects EntryRun.EntryRun (Seq.Seq effect)
  deriving (Eq, Ord, Show)
