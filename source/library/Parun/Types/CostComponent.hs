{-# LANGUAGE Safe #-}

module Parun.Types.CostComponent where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.ComputedLife as ComputedLife
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostRole as CostRole
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnPayer as CountersOnPayer
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaSubstitute as ManaSubstitute
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapPermanents as TapPermanents

-- | One component of a Parun.Types.Cost's non-mana part (CR 601.2f).
--
-- Open-half card data. What the rules core takes from it is a classification
-- (can this be paid? does it touch a library?) and never the identity of a
-- component.
data CostComponent keyword
  = -- | CR 107.5: tap this permanent, if untapped; CR 302.6 gates it on summoning sickness.
    TapThis
  | -- | CR 107.6: {Q}, untap this permanent, if tapped; CR 302.6 gates it as it gates TapThis.
    UntapThis
  | -- | CR 701.43a as a cost / Basri, Tomorrow's Champion: exert this permanent.
    ExertThis
  | -- | CR 701.21a / Mindslaver: sacrifice the object the cost is on.
    SacrificeThis
  | -- | CR 118.1: return the permanent the cost is on to its owner's hand.
    ReturnThis
  | -- | CR 119.4: pay this much life, payable only out of a life total at least that large.
    PayLife CostAmount.CostAmount
  | -- | CR 119.4: pay the life the payload computes; unpayable while undefined (CR 903.4f).
    PayComputedLife (ComputedLife.ComputedLife keyword)
  | -- | CR 701.21a: sacrifice this many permanents matching the Filter, the payer's choice.
    Sacrifice (Sacrifice.Sacrifice keyword)
  | -- | CR 702.122a / 701.21a: tap, or sacrifice, matching permanents of at least this total power.
    TapForTotalPower (TapForTotalPower.TapForTotalPower keyword)
  | -- | CR 601.2f: tap, or untap, exactly this many matching permanents, exempt from CR 302.6.
    TapPermanents (TapPermanents.TapPermanents keyword)
  | -- | CR 118.1: return exactly this many matching permanents to their owners' hands or libraries.
    ReturnPermanents (ReturnPermanents.ReturnPermanents keyword)
  | -- | CR 118.1 / 406.2: exile exactly this many matching permanents, or spells.
    ExilePermanents (ExilePermanents.ExilePermanents keyword)
  | -- | CR 701.3d: unattach one matching permanent, which stays on the battlefield.
    Unattach (Filter.Filter keyword)
  | -- | CR 601.2f / 701.9b: discard this many matching cards from hand, or every one.
    DiscardCards (DiscardCards.DiscardCards keyword)
  | -- | CR 702.29a / 702.77a: discard the card the cost is on, logging this cause (CR 702.29c).
    DiscardThis DiscardCause.DiscardCause
  | -- | CR 701.20a: reveal the card the cost is on from hand, so it functions there (CR 113.6j).
    RevealThis
  | -- | CR 118.12: put one matching card from the payer's hand onto the battlefield.
    PutCardFromHandOntoBattlefield (Filter.Filter keyword)
  | -- | CR 107.14: pay this many of the player's counters of this kind.
    PayPlayerCounters PlayerCounterKind.PlayerCounterKind CostAmount.CostAmount
  | -- | CR 606.4: put this many loyalty counters on the permanent the cost is on.
    AddLoyaltyToThis Natural.Natural
  | -- | CR 606.4: remove this many loyalty counters from the permanent, if it has them (CR 606.6).
    RemoveLoyaltyFromThis CostAmount.CostAmount
  | -- | CR 118.1: remove this many counters of one kind from this permanent, or the slot's.
    RemoveCountersFromThis (CountersOnThis.CountersOnThis keyword)
  | -- | CR 118.1: remove this many counters from matching permanents, or suspended cards.
    RemoveCounters (CountersFromPermanents.CountersFromPermanents keyword)
  | -- | CR 118.1 / 701.63a: put this many counters of one kind on this permanent, or the slot's.
    PutCountersOnThis (CountersOnThis.CountersOnThis keyword)
  | -- | CR 118.1 / 122.1: the paying player gets this many counters of one kind.
    PutCountersOnPayer CountersOnPayer.CountersOnPayer
  | -- | CR 701.68a: put N -1\/-1 counters on a creature the payer controls (CR 701.68b).
    Blight (BlightCost.BlightCost keyword)
  | -- | CR 701.61a: forage, the sacrifice half limited to the Foods this Filter admits.
    --
    -- Card data decodes to Filter.And []; only
    -- Parun.Engine.Cost.withoutForbiddenPayments narrows it.
    Forage (Filter.Filter keyword)
  | -- | CR 705.1: flip one coin of CR 705.2's win/lose kind; a lost flip pays the cost too.
    FlipCoin
  | -- | CR 706.1: roll one die with this many sides, the result bound under Binding.rollTotal.
    RollDie Natural.Natural
  | -- | CR 406.2 / 400.3: move the object the cost is on out of a zone, to a CostDestination.
    MoveThisFrom MoveThisFrom.MoveThisFrom
  | -- | CR 406.2 / 400.3: move this many matching cards, or every one, out of the graveyards named.
    MoveCardsFromGraveyard (MoveCardsFromGraveyard.MoveCardsFromGraveyard keyword)
  | -- | CR 702.167a: exile this many, or at least so many, matching permanents or graveyard cards.
    ExileMaterials (ExileMaterials.ExileMaterials keyword)
  | -- | CR 406.2: exile the topmost cards of the paying player's graveyard the payload admits.
    ExileTopFromGraveyard (ExileTopFromGraveyard.ExileTopFromGraveyard keyword)
  | -- | CR 406.4: put a matching exiled card into its owner's graveyard, an unseen one at random.
    PutExiledIntoGraveyard (Filter.Filter keyword)
  | -- | CR 701.59a: collect evidence of this amount; the role says if CR 701.59c's link reaches it.
    CollectEvidence CostRole.CostRole CostAmount.CostAmount
  | -- | CR 701.59a: collect evidence N, N the targeted permanents' total mana value (CR 601.2c).
    CollectEvidenceOfTargets
  | -- | CR 406.2: exile matching objects whose tally compares so; not CR 701.59a's evidence.
    ExileCardsTotalling (ExileCardsTotalling.ExileCardsTotalling keyword)
  | -- | CR 406.2 / 400.3: exile this many matching cards from hand, or put them atop the library.
    MoveCardsFromHand (MoveCardsFromHand.MoveCardsFromHand keyword)
  | -- | CR 701.20a: reveal this many matching cards from hand, or all, spending none (CR 701.20b).
    RevealCardsFromHand (CardsFromHand.CardsFromHand keyword)
  | -- | CR 701.4a: behold this many distinct matching objects, in hand or on the battlefield.
    Behold (Behold.Behold keyword)
  | -- | CR 701.4a / 406.2: behold one matching object and exile it, linking it (CR 607.2q).
    BeholdAndExile (Filter.Filter keyword)
  | -- | CR 701.17a / 406.2: mill, or exile, this many cards off the top of the payer's library.
    --
    -- It moves a card out of a library, which CR 605.1a bars from a mana
    -- ability, and into a public zone, which puts the payment in CR 601.2h's
    -- second pass; DrawCard does only the first.
    MoveTopOfLibrary MoveTopOfLibrary.MoveTopOfLibrary
  | -- | CR 701.20a: reveal the top this-many cards of the payer's library, which stay there.
    RevealTopOfLibrary Natural.Natural
  | -- | CR 121.1 as a cost / Psychic Vortex: the paying player draws a card.
    DrawCard
  | -- | Reveal the payer's own secret choice for this object; unpayable where there is none.
    RevealSecretChoice
  | -- | CR 706.8a: a result of this value stored on this permanent stops being stored there.
    UnstoreResult Natural.Natural
  | -- | CR 305.2a / Boulder Jockey: {D}, give up one of the payer's remaining land plays this turn.
    GiveUpLandPlay
  | -- | CR 119.3 / 111.2 / 121.1: players other than the payer gain life, create a token or draw.
    PlayersAct PlayersActCost.PlayersActCost
  | -- | CR 106.3: the paying player adds one mana of this type; no mana ability (CR 605.5a).
    AddMana ManaType.ManaType
  | -- | CR 613.1b: the paying player gains control, indefinitely, of one matching permanent.
    GainControl (Filter.Filter keyword)
  | -- | CR 108.3b: give an opponent a matching card the payer owns from outside the game.
    GiveFromOutsideTheGame (Filter.Filter keyword)
  | -- | CR 400.11c: bring in cards the payer owns from outside the game, linked if exiled (CR 607.2q).
    FromOutsideTheGame (FromOutsideTheGame.FromOutsideTheGame keyword)
  | -- | CR 702.174a: promise this gift to an opponent, recorded in ObjectChoices.players.
    ChooseOpponent Gift.Gift
  | -- | CR 601.2h: the paying player chooses this quality, recorded on the object the cost is on.
    --
    -- Unprinted: any quality but a subtype of a family, a number by choice up to a most, or a word, which Parun.Codec.CostComponent.unprintedAsCost refuses.
    ChooseQuality (ChosenQuality.ChosenQuality keyword)
  | -- | CR 701.67a: an untapped artifact or creature may be tapped for each of this generic mana.
    --
    -- A licence and not a payment: the mana is in the cost's own mana part, so
    -- `payComponent` spends nothing for this arm and `claimOf` states no claim.
    --
    -- The number caps the substitution (CR 701.67b) even where the total cost
    -- holds other generic mana.
    Waterbend CostAmount.CostAmount
  | -- | CR 118.9 / 701.67a: Waterbend's licence on an alternative cost, these amounts summed.
    WaterbendInstead [CostAmount.CostAmount]
  | -- | CR 602.1e / 609.4b: this may be spent rather than pay each mana of the total cost.
    InsteadOfMana (ManaSubstitute.ManaSubstitute keyword)
  | -- | CR 101.1: the X announced for this cost can't be less than this; a limit and not a payment.
    VariableAtLeast Natural.Natural
  | -- | CR 107.3: X is this number for a spell cast for this cost; a definition and not a payment.
    VariableIs Natural.Natural
  | -- | CR 118.1: the next this-many components are one printed instruction, paid as one event.
    OneInstruction Natural.Natural
  | -- | CR 118.6 / 601.2f: pay the mana cost of the object named, folded into the mana part.
    PayManaCostOf (ManaCostSource.ManaCostSource keyword)
  deriving (Eq, Ord, Show)
