{-# LANGUAGE Safe #-}

-- CR 605.1a's classification, of an ability (`isManaAbility`), an effect
-- (`manaProduced`, `movesLibraryCard`) and a cost component
-- (`costMovesLibraryCard`), and the questions the mana supply model and
-- Parun.Engine.Cost ask beside them.
--
-- Its own module to avoid import cycles: Parun.Engine.Projection needs it for
-- Filter.HasActivatedAbility, below Parun.Engine.Mana and Parun.Engine.Cost,
-- and in Parun.Engine.Resolve it would make Mana -> Resolve -> Combat a cycle
-- (CR 508.1j).
--
-- Casing on Effect or CostComponent here is not a breach of design.md section
-- 1: each function is a CLASSIFICATION, and every arm answers the one question
-- in the type.
module Parun.Engine.ManaAbility where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Loyalty as Loyalty
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.Settled as Settled
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePair as ZonePair

-- CR 605.1a: an activated ability is a mana ability if it could add mana AND
-- doesn't target AND moves no card to or from a library AND is not itself a
-- loyalty ability (CR 606.2; Sarkhan, Fireblood's mana +1 uses the stack).
--
-- Asked of the WHOLE ability, across every mode; CR 605.2 keeps it a mana
-- ability even where the game state stops it producing.
--
-- DECLARING a slot is what disqualifies it, not filling one (CR 115.6).
--
-- The library clause reads the effects and the activation cost alike:
-- Millikin's "{T}, Mill a card: Add {C}" is disqualified by its cost alone.
--
-- CR 605.1a's closing sentence, about replacement effects, holds by
-- construction: every clause reads the PRINTED effects, and self-replacement
-- ones are written into those.
isManaAbility :: ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
isManaAbility ab =
  let effects = Modal.allEffects (ActivatedAbility.modal ab)
   in not (Foldable.null (Maybe.mapMaybe manaProduced effects))
        && Map.null (Modal.allTargetSlots (ActivatedAbility.modal ab))
        && not (Foldable.any movesLibraryCard effects)
        && not (Foldable.any costMovesLibraryCard (Cost.components (ActivatedAbility.cost ab)))
        && not (Loyalty.isLoyaltyCost (ActivatedAbility.cost ab))

-- CR 605.1a's kind and the CR 602.1a cost of each ability on a roster, plus one
-- {T} mana ability for each of the `intrinsic` CR 305.6 abilities the object
-- has, since no roster holds them: Filter.View's activatedAbilityCosts, filled
-- by every view builder through this one function so that they cannot disagree
-- about one object. One entry per ability, sorted, CR 113.2c's instances each
-- counting.
abilityCosts :: Int -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [(AbilityKind.AbilityKind, Cost.Cost Keyword.Keyword)]
abilityCosts intrinsic roster =
  List.sort (replicate intrinsic (AbilityKind.ManaAbility, Cost.MkCost Nothing [CostComponent.TapThis]) <> fmap (\ab -> (activatedKind ab, ActivatedAbility.cost ab)) roster)

-- | CR 605.1a's side of one activated ability.
activatedKind :: ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> AbilityKind.AbilityKind
activatedKind ab = if isManaAbility ab then AbilityKind.ManaAbility else AbilityKind.NonManaAbility

-- CR 605.1b: a TRIGGERED ability is a mana ability if it doesn't require a
-- target, triggers from the activation or resolution of an activated mana
-- ability or from mana being added to a player's mana pool, and could add mana
-- when it resolves.
--
-- Asked of the EVENT that fired it as well as of the ability (CR 605.5a): an
-- ability that could produce mana but triggers from an event other than
-- activating a mana ability is not one. CR 605.1b's second alternative lacks
-- that qualification, and 605.5a is the narrower statement; Caged Sun's ruling
-- (2022-06-10) reads it the same way.
--
-- No library clause and no loyalty clause: CR 605.1b states neither.
--
-- Asked of the WHOLE ability across every mode, as `isManaAbility` is (CR
-- 605.2).
isTriggeredManaAbility :: Maybe GameEvent.GameEvent -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
isTriggeredManaAbility event ab = firedFromManaAbility event && mayBeTriggeredManaAbility ab

-- CR 605.1b asked of the ability alone, whatever fired it: every clause of
-- `isTriggeredManaAbility` but CR 605.5a's.
mayBeTriggeredManaAbility :: TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
mayBeTriggeredManaAbility ab =
  triggersFromMana (TriggeredAbility.condition ab)
    && not (Foldable.null (Maybe.mapMaybe manaProduced (Modal.allEffects (TriggeredAbility.modal ab))))
    && Map.null (Modal.allTargetSlots (TriggeredAbility.modal ab))

-- | CR 605.1b's side of one triggered ability, asked of the ability alone
-- (mayBeTriggeredManaAbility): what a layer-6 removal of one kind and
-- anyManaAbility see.
triggeredKind :: TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> AbilityKind.AbilityKind
triggeredKind ab = if mayBeTriggeredManaAbility ab then AbilityKind.ManaAbility else AbilityKind.NonManaAbility

-- | CR 605.1: is any of these a mana ability, given the kinds `abilityCosts`
-- measured of the activated ones? Every view builder's answer to
-- Filter.HasAbility's AbilityTrait.IsManaAbility.
anyManaAbility :: [(AbilityKind.AbilityKind, Cost.Cost Keyword.Keyword)] -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Bool
anyManaAbility activated triggered =
  Foldable.elem AbilityKind.ManaAbility (fmap fst activated <> fmap triggeredKind triggered)

-- CR 605.5a asked of the event a trigger fired from: was an activated mana
-- ability what happened? Asked beside `triggersFromMana`, since a condition can
-- match events of either kind (Caged Sun's does).
--
-- NOTHING for a trigger with no event to name -- a state trigger (CR 603.8), a
-- reflexive one (CR 603.12), an inherent one -- which CR 605.1b's middle clause
-- excludes anyway.
--
-- A WILDCARD: -Werror will not name this site when another mana event is added.
firedFromManaAbility :: Maybe GameEvent.GameEvent -> Bool
firedFromManaAbility event = case event of
  -- CR 106.12: being tapped for mana IS the resolution of an activated mana
  -- ability, so the event carries no cause of its own.
  Just (GameEvent.TappedForMana _) -> True
  -- CR 605.1b's second alternative, narrowed by CR 605.5a to the additions an
  -- activated mana ability made.
  Just (GameEvent.ManaAdded added) -> ManaAdded.cause added == ManaAddedCause.ManaAbility
  -- CR 605.3b's own moment, or CR 605.4a's.
  --
  -- Unprinted: an ability adding mana as a triggered mana ability resolves,
  -- which CR 605.5a puts on the stack and this would not. Parun.CardSpec's "CR
  -- 605.5a no card adds mana whenever its own mana ability resolves" keeps it out
  -- of card data.
  Just (GameEvent.ManaAbilityResolved _) -> True
  _ -> False

-- CR 605.1b's middle clause, asked of one condition: does it trigger from the
-- activation or resolution of an activated mana ability, or from mana being
-- added to a player's mana pool? A CLASSIFICATION of a trigger condition, not a
-- case on an effect's identity.
--
-- A WILDCARD: -Werror will not name this site when a mana-watching condition is
-- added, and each such condition owes an arm here.
--
-- CR 603.1b's AnyOf falls to the wildcard, though the rule would want it a mana
-- ability if EVERY disjunct met CR 605.1b; no card prints one.
triggersFromMana :: TriggerCondition.TriggerCondition -> Bool
triggersFromMana condition = case condition of
  -- CR 106.12 makes "tapped for mana" the resolution of an activated mana
  -- ability, which is CR 605.1b's first alternative in as many words.
  TriggerCondition.TappedForMana _ -> True
  -- CR 605.1b's second alternative in as many words, "mana being added to a
  -- player's mana pool".
  TriggerCondition.AbilityAddsMana {} -> True
  -- CR 605.1b's first alternative read off the resolving ability's own source
  -- rather than through CR 106.12a's tap: "whenever a mana ability of this
  -- creature resolves" (Tyvar the Bellicose). True here and still not a mana
  -- ability on that card, CR 605.5a's third clause deciding it -- the ability
  -- could not produce mana, so isTriggeredManaAbility's "could add mana"
  -- conjunct fails and the trigger uses the stack.
  TriggerCondition.SelfManaAbilityResolves -> True
  _ -> False

-- CR 605.1a's library clause read of ONE cost component: does paying it move a
-- card to or from a library? `movesLibraryCard`'s cost-side twin, and the two
-- must not drift.
--
-- NOT CR 601.2h's question, which Parun.Engine.Cost.paidInSecondPass asks: that
-- is about a card moving from a library to a PUBLIC zone, this about a library
-- at either end.
--
-- EXHAUSTIVE with no wildcard, so that -Werror makes a new component answer
-- here.
costMovesLibraryCard :: CostComponent.CostComponent Keyword.Keyword -> Bool
costMovesLibraryCard component = case component of
  -- CR 701.17a and CR 406.2 move the cards out of the paying player's library.
  CostComponent.MoveTopOfLibrary _ -> True
  -- CR 701.20a shows the cards and CR 701.20b leaves them in the library.
  CostComponent.RevealTopOfLibrary _ -> False
  -- CR 121.1 moves the top card out of the library into the hand.
  CostComponent.DrawCard -> True
  CostComponent.RevealSecretChoice -> False
  -- CR 701.20b leaves the card in the hand.
  CostComponent.RevealThis -> False
  -- A hand, a graveyard, the battlefield and the stack -- CR 605.1a names a
  -- LIBRARY and none of these is one.
  CostComponent.DiscardCards {} -> False
  CostComponent.DiscardThis _ -> False
  CostComponent.PutCardFromHandOntoBattlefield _ -> False
  CostComponent.SacrificeThis -> False
  CostComponent.Sacrifice {} -> False
  CostComponent.ReturnThis -> False
  CostComponent.ReturnPermanents {} -> False
  CostComponent.ExilePermanents {} -> False
  CostComponent.Unattach _ -> False
  -- Gurzigost's, Daniels, Temporal Agent's and Leashling's costs put the cards
  -- INTO a library. A fence: no mana ability prints any of them, so no test
  -- observes the answer.
  CostComponent.MoveCardsFromGraveyard move -> intoLibrary (MoveCardsFromGraveyard.destination move)
  CostComponent.MoveThisFrom move -> intoLibrary (MoveThisFrom.destination move)
  CostComponent.MoveCardsFromHand move -> intoLibrary (MoveCardsFromHand.destination move)
  CostComponent.ExileMaterials {} -> False
  CostComponent.ExileTopFromGraveyard _ -> False
  CostComponent.PutExiledIntoGraveyard _ -> False
  CostComponent.CollectEvidence {} -> False
  CostComponent.ExileCardsTotalling _ -> False
  CostComponent.CollectEvidenceOfTargets -> False
  CostComponent.BeholdAndExile _ -> False
  -- These move no card at all -- CR 701.20b leaves a revealed card in the zone it
  -- was shown from, and CR 701.4a leaves whichever object was beheld where it
  -- was.
  CostComponent.RevealCardsFromHand _ -> False
  CostComponent.Behold _ -> False
  CostComponent.TapThis -> False
  CostComponent.UntapThis -> False
  CostComponent.ExertThis -> False
  CostComponent.TapForTotalPower {} -> False
  CostComponent.TapPermanents {} -> False
  CostComponent.PayLife _ -> False
  CostComponent.PayComputedLife _ -> False
  CostComponent.PayPlayerCounters _ _ -> False
  CostComponent.AddLoyaltyToThis _ -> False
  CostComponent.RemoveLoyaltyFromThis _ -> False
  CostComponent.RemoveCountersFromThis _ -> False
  CostComponent.RemoveCounters {} -> False
  CostComponent.PutCountersOnThis _ -> False
  CostComponent.PutCountersOnPayer _ -> False
  CostComponent.Blight _ -> False
  -- CR 701.61a moves cards out of a GRAVEYARD and a Food off the battlefield,
  -- neither of which is a library, so this cost leaves CR 605.1a's clause intact
  -- -- Thornvault Forager's "{T}, Forage: Add two mana" is a mana ability.
  CostComponent.Forage _ -> False
  -- CR 706.1's roll, FlipCoin's answer just below and for its reason.
  CostComponent.RollDie _ -> False
  -- CR 705.1's coin is not a card and no zone is touched, so this cost leaves
  -- CR 605.1a's clause intact too -- the arm above's answer.
  CostComponent.FlipCoin -> False
  -- CR 702.174a names a player and no card, the arm above's answer.
  CostComponent.ChooseOpponent _ -> False
  CostComponent.PlayersAct cost -> case PlayersActCost.action cost of
    PlayerCostAction.GainLife _ -> False
    PlayerCostAction.CreateToken _ -> False
    -- DrawCard's answer: CR 605.1a doesn't ask whose library.
    PlayerCostAction.DrawCards _ -> True
  CostComponent.AddMana _ -> False
  CostComponent.GainControl _ -> False
  CostComponent.ChooseQuality _ -> False
  CostComponent.Waterbend _ -> False
  CostComponent.WaterbendInstead _ -> False
  CostComponent.TapInsteadOfMana _ -> False
  CostComponent.VariableAtLeast _ -> False
  CostComponent.OneInstruction _ -> False
  CostComponent.PayManaCostOf _ -> False

-- CR 601.2g-h: the zone paying this component, of a mana ability's cost or
-- beside the reader in one cost, could put a known card into before a part
-- reading that zone is paid: a graveyard or a hand. Asked of the
-- component alone, so it over-admits: an empty hand, a token, a permanent
-- another player owns. Parun.Engine.Cost.arriving and fedInto read it.
--
-- EXHAUSTIVE with no wildcard, costMovesLibraryCard's posture.
costFills :: CostComponent.CostComponent Keyword.Keyword -> Maybe Zone.Zone
costFills component = case component of
  -- CR 701.21a and CR 701.9a put the card into its owner's graveyard.
  CostComponent.SacrificeThis -> Just Zone.Graveyard
  CostComponent.Sacrifice {} -> Just Zone.Graveyard
  CostComponent.DiscardCards {} -> Just Zone.Graveyard
  CostComponent.DiscardThis _ -> Just Zone.Graveyard
  -- CR 701.61a's Food is sacrificed.
  CostComponent.Forage _ -> Just Zone.Graveyard
  -- CR 701.17a, where the move is a mill.
  CostComponent.MoveTopOfLibrary move -> Monad.guard (MoveTopOfLibrary.destination move == Zone.Graveyard) *> Just Zone.Graveyard
  CostComponent.PutExiledIntoGraveyard _ -> Just Zone.Graveyard
  -- CR 400.3 puts the card into its owner's hand.
  CostComponent.ReturnThis -> Just Zone.Hand
  CostComponent.ReturnPermanents {} -> Just Zone.Hand
  -- A hand, a library or exile: CostDestination names no graveyard.
  CostComponent.MoveCardsFromGraveyard move -> intoHand (MoveCardsFromGraveyard.destination move)
  CostComponent.MoveThisFrom move -> intoHand (MoveThisFrom.destination move)
  CostComponent.MoveCardsFromHand move -> intoHand (MoveCardsFromHand.destination move)
  CostComponent.ExilePermanents {} -> Nothing
  CostComponent.ExileMaterials {} -> Nothing
  CostComponent.ExileTopFromGraveyard _ -> Nothing
  CostComponent.CollectEvidence {} -> Nothing
  CostComponent.ExileCardsTotalling _ -> Nothing
  CostComponent.CollectEvidenceOfTargets -> Nothing
  CostComponent.BeholdAndExile _ -> Nothing
  CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
  -- These move no card.
  CostComponent.Unattach _ -> Nothing
  CostComponent.RevealTopOfLibrary _ -> Nothing
  -- CR 121.1 puts the card into the hand, but an unknown one (CR 401.2), which
  -- Parun.Engine.Cost.afterDraws answers for.
  CostComponent.DrawCard -> Nothing
  CostComponent.RevealSecretChoice -> Nothing
  CostComponent.RevealThis -> Nothing
  CostComponent.RevealCardsFromHand _ -> Nothing
  CostComponent.Behold _ -> Nothing
  CostComponent.TapThis -> Nothing
  CostComponent.UntapThis -> Nothing
  CostComponent.ExertThis -> Nothing
  -- CR 701.21a for a sacrifice, Sacrifice's answer above; a tap fills nothing.
  CostComponent.TapForTotalPower payload -> Monad.guard (TapForTotalPower.act payload == TotalPowerAct.Sacrifice) *> Just Zone.Graveyard
  CostComponent.TapPermanents {} -> Nothing
  CostComponent.PayLife _ -> Nothing
  CostComponent.PayComputedLife _ -> Nothing
  CostComponent.PayPlayerCounters _ _ -> Nothing
  CostComponent.AddLoyaltyToThis _ -> Nothing
  CostComponent.RemoveLoyaltyFromThis _ -> Nothing
  CostComponent.RemoveCountersFromThis _ -> Nothing
  CostComponent.RemoveCounters {} -> Nothing
  CostComponent.PutCountersOnThis _ -> Nothing
  CostComponent.PutCountersOnPayer _ -> Nothing
  -- CR 704.3: a creature its counters kill dies only when state-based actions
  -- are next checked, after the payment.
  CostComponent.Blight _ -> Nothing
  CostComponent.RollDie _ -> Nothing
  CostComponent.FlipCoin -> Nothing
  CostComponent.ChooseOpponent _ -> Nothing
  CostComponent.PlayersAct _ -> Nothing
  CostComponent.AddMana _ -> Nothing
  CostComponent.GainControl _ -> Nothing
  CostComponent.ChooseQuality _ -> Nothing
  CostComponent.Waterbend _ -> Nothing
  CostComponent.WaterbendInstead _ -> Nothing
  CostComponent.TapInsteadOfMana _ -> Nothing
  CostComponent.VariableAtLeast _ -> Nothing
  CostComponent.OneInstruction _ -> Nothing
  CostComponent.PayManaCostOf _ -> Nothing

-- `costFills` asked of a graveyard.
costFillsGraveyard :: CostComponent.CostComponent Keyword.Keyword -> Bool
costFillsGraveyard component = costFills component == Just Zone.Graveyard

-- The hand, where a cost moving cards puts them there.
intoHand :: CostDestination.CostDestination -> Maybe Zone.Zone
intoHand destination = Monad.guard (destination == CostDestination.Hand) *> Just Zone.Hand

-- Whether a cost moving cards puts them into a library, costMovesLibraryCard's
-- question of a destination.
intoLibrary :: CostDestination.CostDestination -> Bool
intoLibrary destination = case destination of
  CostDestination.LibraryTop -> True
  CostDestination.LibraryBottom -> True
  CostDestination.Exile -> False
  CostDestination.Hand -> False

-- CR 605: does this effect add mana, and on what instruction?
--
-- Returns the WHOLE ManaAddition rather than a settled ManaType: CR 605.1a asks
-- whether the ability COULD add mana, which an unresolved colour choice answers
-- yes to, and CR 605.3b's inline payment has to stamp the restriction (CR
-- 106.6) and retention (CR 106.4) onto every unit it adds and send each share
-- to its recipient's pool (Mana.recipientsOf). None of those narrows the
-- classification.
--
-- Exhaustive, not over Parun.Engine.Children: a classification, every arm
-- judged by someone reading it.
manaProduced :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe ManaAddition.ManaAddition
manaProduced effect = case effect of
  Effect.AddMana addition -> Just addition
  Effect.Firebend addition -> Just addition
  -- The mana comes from the abilities this makes a player activate, each of
  -- which is its own CR 605.1a ability with its own AddMana; this instruction
  -- adds none. CR 605.1a's first criterion excludes it from being a mana
  -- ability anyway, Drain Power's sentence naming a target player.
  Effect.ActivateManaAbilities {} -> Nothing
  -- Mana reaches a pool without an instruction that ADDS it (CR 106.13), so
  -- there is no ManaAddition to answer with and nothing for the CR 605.3b
  -- payment path to stamp. Rule 106.13 closes the category at one card, and
  -- that card is a sorcery, so no ability can be classified by this arm.
  Effect.MoveMana {} -> Nothing
  Effect.DealDamage (DealDamage.MkDealDamage {}) -> Nothing
  Effect.Fight {} -> Nothing
  Effect.ModifyTarget {} -> Nothing
  Effect.ChangeText {} -> Nothing
  Effect.Search {} -> Nothing
  Effect.ExileAllGraveyards -> Nothing
  Effect.Proliferate _ -> Nothing
  Effect.Rethrow -> Nothing
  Effect.RerollStoredResults _ -> Nothing
  Effect.ChooseCardName _ -> Nothing
  Effect.ChooseQuality _ -> Nothing
  Effect.FromOutsideTheGame _ -> Nothing
  Effect.ExileThisSpell -> Nothing
  Effect.Bolster _ -> Nothing
  Effect.Adapt _ -> Nothing
  Effect.Amass _ -> Nothing
  Effect.Blight _ -> Nothing
  Effect.Earthbend _ -> Nothing
  Effect.Airbend _ -> Nothing
  Effect.Assimilate _ -> Nothing
  Effect.TemptWithTheRing -> Nothing
  Effect.OpenAttraction -> Nothing
  Effect.RollToVisit -> Nothing
  Effect.Planeswalk {} -> Nothing
  Effect.ChaosEnsues {} -> Nothing
  Effect.RollPlanarDie -> Nothing
  Effect.Abandon -> Nothing
  Effect.SetInMotion _ -> Nothing
  Effect.ClaimPrize -> Nothing
  Effect.Forage -> Nothing
  Effect.Populate _ -> Nothing
  Effect.TimeTravel -> Nothing
  Effect.Recruit -> Nothing
  Effect.Discover _ -> Nothing
  Effect.Learn -> Nothing
  Effect.Cloak {} -> Nothing
  Effect.ManifestDread {} -> Nothing
  Effect.Venture {} -> Nothing
  Effect.ExileHandThenDraw -> Nothing
  Effect.Note {} -> Nothing
  Effect.PlayerSacrifices {} -> Nothing
  Effect.Vote {} -> Nothing
  Effect.Bid {} -> Nothing
  Effect.RestartGame _ -> Nothing
  Effect.ControlPlayerNext _ -> Nothing
  Effect.ControlPlayerThisResolution _ -> Nothing
  Effect.Destroy {} -> Nothing
  Effect.Sacrifice _ -> Nothing
  Effect.TurnFaceDown _ -> Nothing
  Effect.TurnFaceUp _ -> Nothing
  Effect.RemoveFromCombat _ -> Nothing
  Effect.BlockAttacker _ -> Nothing
  Effect.ReselectAttack _ -> Nothing
  Effect.JoinAttack _ -> Nothing
  Effect.BecomesBlocked _ -> Nothing
  Effect.SwitchBlockers _ -> Nothing
  Effect.ExchangeBlocks _ -> Nothing
  Effect.MoveToZone {} -> Nothing
  Effect.Draw {} -> Nothing
  Effect.Mill {} -> Nothing
  Effect.Reveal {} -> Nothing
  Effect.LookAt {} -> Nothing
  Effect.Arrange {} -> Nothing
  Effect.Scry {} -> Nothing
  Effect.Surveil {} -> Nothing
  Effect.Fateseal {} -> Nothing
  Effect.Clash {} -> Nothing
  Effect.AsYouCascade {} -> Nothing
  Effect.Explore {} -> Nothing
  Effect.Assemble {} -> Nothing
  Effect.Reassemble {} -> Nothing
  Effect.Crank -> Nothing
  Effect.Connive {} -> Nothing
  Effect.Discard {} -> Nothing
  Effect.LoseLife {} -> Nothing
  Effect.GainLife {} -> Nothing
  Effect.ExchangeLifeTotals _ -> Nothing
  Effect.ExchangeValues _ -> Nothing
  Effect.ExchangeZones _ -> Nothing
  Effect.ExchangeCardZones _ -> Nothing
  Effect.SetLifeTotal {} -> Nothing
  Effect.LoseGame {} -> Nothing
  Effect.WinGame {} -> Nothing
  Effect.ResetCommanderTax {} -> Nothing
  Effect.DrawGame {} -> Nothing
  Effect.ReverseTurnOrder {} -> Nothing
  Effect.RedistributeLifeTotals -> Nothing
  Effect.IncreaseSpeed {} -> Nothing
  Effect.DecreaseSpeed {} -> Nothing
  Effect.Create {} -> Nothing
  Effect.Conjure {} -> Nothing
  Effect.CreateCopy {} -> Nothing
  Effect.BecomeCopy {} -> Nothing
  Effect.CopyStackObject {} -> Nothing
  Effect.SetX {} -> Nothing
  Effect.Replace {} -> Nothing
  Effect.SkipPhase {} -> Nothing
  -- CR 615.5's rider is not descended into, the same stop Effect.Create makes at
  -- a minted token's abilities: this asks what the effect ITSELF adds, and a
  -- prevention adds no mana. A rider that did would be a mana clause nothing in
  -- the pool prints, and CR 605.1a would then want it seen here.
  Effect.PreventNextDamage {} -> Nothing
  Effect.LaterPayment {} -> Nothing
  Effect.PreventAllDamage {} -> Nothing
  Effect.NextDamageInstance {} -> Nothing
  Effect.RedirectDamage {} -> Nothing
  Effect.Counter {} -> Nothing
  Effect.PutCounters {} -> Nothing
  Effect.Divide {} -> Nothing
  Effect.PutCountersFrom {} -> Nothing
  Effect.PutCounterOfEachKind {} -> Nothing
  Effect.RemoveCounters {} -> Nothing
  Effect.RemoveCountersAmong {} -> Nothing
  Effect.MoveCounters {} -> Nothing
  Effect.GainPlayerCounters {} -> Nothing
  Effect.RemovePlayerCounters {} -> Nothing
  Effect.PayAny _ -> Nothing
  Effect.ChooseNumber _ -> Nothing
  Effect.BindAmount _ -> Nothing
  Effect.BindPlayers _ -> Nothing
  Effect.BindObjects _ -> Nothing
  Effect.BindLeaders _ -> Nothing
  Effect.Tap _ -> Nothing
  Effect.Untap _ -> Nothing
  Effect.Unattach _ -> Nothing
  Effect.Detain _ -> Nothing
  Effect.Goad _ -> Nothing
  Effect.Pair _ -> Nothing
  Effect.GrantLookAtExiled _ -> Nothing
  Effect.MakePlotted _ -> Nothing
  Effect.PromoteToCommander _ -> Nothing
  Effect.MakeForetold _ -> Nothing
  Effect.MakeWarped _ -> Nothing
  Effect.DoesNotUntapNext _ -> Nothing
  Effect.ReturnDuringNextUntap _ -> Nothing
  Effect.Transform _ -> Nothing
  Effect.Convert _ -> Nothing
  Effect.Flip _ -> Nothing
  -- CR 701.42a puts cards onto the battlefield; it adds no mana.
  Effect.Meld {} -> Nothing
  Effect.PhaseOut _ -> Nothing
  Effect.AddPhases _ -> Nothing
  Effect.AddStep _ -> Nothing
  Effect.EndTurn -> Nothing
  Effect.EndCombatPhase -> Nothing
  Effect.GainControl (GainControl.MkGainControl {}) -> Nothing
  Effect.ExchangeControl _ -> Nothing
  Effect.ArmDelayedTrigger {} -> Nothing
  Effect.AffectPlayers {} -> Nothing
  Effect.RequireBlock {} -> Nothing
  Effect.Prohibit {} -> Nothing
  Effect.ForbidAttack {} -> Nothing
  Effect.ForbidBeingBlocked {} -> Nothing
  Effect.WaiveRule {} -> Nothing
  Effect.RequireAttack {} -> Nothing
  Effect.CreateEmblem {} -> Nothing
  Effect.BecomeMonarch {} -> Nothing
  Effect.TakeTheInitiative {} -> Nothing
  Effect.Designate (Designate.MkDesignate {}) -> Nothing
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> Nothing
  Effect.Undesignate _ -> Nothing
  Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> Nothing
  Effect.CounterAndMark _ -> Nothing
  Effect.BecomeProtector _ -> Nothing
  Effect.Mentor _ -> Nothing
  Effect.Exploit -> Nothing
  Effect.GiveGift -> Nothing
  Effect.ItBecomes _ -> Nothing
  Effect.ExileHaunting {} -> Nothing
  Effect.Attach _ -> Nothing
  Effect.AttachAsThoughCreature _ -> Nothing
  Effect.AttachTarget {} -> Nothing
  Effect.AttachTargetToEach {} -> Nothing
  Effect.AttachBound {} -> Nothing
  Effect.AttachAll {} -> Nothing
  Effect.PlaySubgame _ -> Nothing
  Effect.ChoosePlayer _ -> Nothing
  Effect.ChoosePlayerAtRandom _ -> Nothing
  Effect.ChooseDamageSource _ -> Nothing
  Effect.ChooseCastSpell _ -> Nothing
  Effect.ChoosePermanents _ -> Nothing
  Effect.ChooseGroup _ -> Nothing
  Effect.RollDie {} -> Nothing
  Effect.FlipCoin {} -> Nothing
  Effect.Guess {} -> Nothing
  Effect.TakeExtraTurn {} -> Nothing
  Effect.ShuffleIntoLibrary {} -> Nothing
  Effect.Ante {} -> Nothing
  Effect.PutSticker {} -> Nothing
  Effect.SetOwner {} -> Nothing
  Effect.ExchangeOwnership {} -> Nothing
  Effect.Shuffle {} -> Nothing
  Effect.OfferCast {} -> Nothing
  Effect.OfferNamedCopy {} -> Nothing
  Effect.OfferNotedCopy {} -> Nothing
  Effect.GrantPlayFromExile {} -> Nothing
  Effect.GrantCopyCast {} -> Nothing
  -- Descended into, unlike CR 615.5's rider above: rule 608.2f's body runs as
  -- part of THIS effect, so an AddMana in it would be mana this ability adds
  -- (CR 605.1a). Mana Echoes writes one.
  -- listToMaybe and not a fold, because one effect answers with at most one
  -- addition: a body holding several is a shape no printing writes, "add one
  -- mana for each ..." being the ManaAddition COUNT rather than a repeated body
  -- (Parun.Types.ManaAddition).
  Effect.ForEach loop -> Maybe.listToMaybe (Maybe.mapMaybe manaProduced (Foldable.toList (Children.loopBodies loop)))
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber _ _ body _ _) -> Maybe.listToMaybe (Maybe.mapMaybe manaProduced (Foldable.toList body))
  Effect.Repeat (Repeat.MkRepeat _ body ifDone _ _ ifAgain _ _) -> Maybe.listToMaybe (Maybe.mapMaybe manaProduced (Foldable.toList (body <> ifDone <> ifAgain)))
  Effect.RepeatIf (RepeatIf.MkRepeatIf process _ ifHolds _) -> Maybe.listToMaybe (Maybe.mapMaybe manaProduced (Foldable.toList (process <> ifHolds)))
  Effect.Heal _ -> Nothing
  Effect.ChooseNewTargets _ -> Nothing
  Effect.ChangeTargets _ -> Nothing

-- CR 608.2d: does this effect have its controller choose a player and bind the
-- answer to a slot, and from which players? Read by Mana.manaSuppliesGiven,
-- which has to know before a mana ability is activated whether "that player"
-- could be the payer.
--
-- A choice made at random (CR 701.9b) is no choice of the controller's, and one
-- inside a loop body binds per iteration, so neither answers here. Exhaustive,
-- not over Parun.Engine.Children: a classification, every arm judged by someone
-- reading it.
playerChoice :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe ChoosePlayer.ChoosePlayer
playerChoice effect = case effect of
  Effect.AddMana _ -> Nothing
  Effect.Firebend _ -> Nothing
  Effect.ActivateManaAbilities {} -> Nothing
  Effect.MoveMana {} -> Nothing
  Effect.DealDamage {} -> Nothing
  Effect.Fight {} -> Nothing
  Effect.ModifyTarget {} -> Nothing
  Effect.ChangeText {} -> Nothing
  Effect.Search {} -> Nothing
  Effect.ExileAllGraveyards -> Nothing
  Effect.Proliferate _ -> Nothing
  Effect.Rethrow -> Nothing
  Effect.RerollStoredResults _ -> Nothing
  Effect.ChooseCardName _ -> Nothing
  Effect.ChooseQuality _ -> Nothing
  Effect.FromOutsideTheGame _ -> Nothing
  Effect.ExileThisSpell -> Nothing
  Effect.Bolster _ -> Nothing
  Effect.Adapt _ -> Nothing
  Effect.Amass _ -> Nothing
  Effect.Blight _ -> Nothing
  Effect.Earthbend _ -> Nothing
  Effect.Airbend _ -> Nothing
  Effect.Assimilate _ -> Nothing
  Effect.TemptWithTheRing -> Nothing
  Effect.OpenAttraction -> Nothing
  Effect.RollToVisit -> Nothing
  Effect.Planeswalk {} -> Nothing
  Effect.ChaosEnsues {} -> Nothing
  Effect.RollPlanarDie -> Nothing
  Effect.Abandon -> Nothing
  Effect.SetInMotion _ -> Nothing
  Effect.ClaimPrize -> Nothing
  Effect.Forage -> Nothing
  Effect.Populate _ -> Nothing
  Effect.TimeTravel -> Nothing
  Effect.Recruit -> Nothing
  Effect.Discover _ -> Nothing
  Effect.Learn -> Nothing
  Effect.Cloak {} -> Nothing
  Effect.ManifestDread {} -> Nothing
  Effect.Venture {} -> Nothing
  Effect.ExileHandThenDraw -> Nothing
  Effect.Note {} -> Nothing
  Effect.PlayerSacrifices {} -> Nothing
  Effect.Vote {} -> Nothing
  Effect.Bid {} -> Nothing
  Effect.RestartGame _ -> Nothing
  Effect.ControlPlayerNext _ -> Nothing
  Effect.ControlPlayerThisResolution _ -> Nothing
  Effect.Destroy {} -> Nothing
  Effect.Sacrifice _ -> Nothing
  Effect.TurnFaceDown _ -> Nothing
  Effect.TurnFaceUp _ -> Nothing
  Effect.RemoveFromCombat _ -> Nothing
  Effect.BlockAttacker _ -> Nothing
  Effect.ReselectAttack _ -> Nothing
  Effect.JoinAttack _ -> Nothing
  Effect.BecomesBlocked _ -> Nothing
  Effect.SwitchBlockers _ -> Nothing
  Effect.ExchangeBlocks _ -> Nothing
  Effect.MoveToZone {} -> Nothing
  Effect.Draw {} -> Nothing
  Effect.Mill {} -> Nothing
  Effect.Reveal {} -> Nothing
  Effect.LookAt {} -> Nothing
  Effect.Arrange {} -> Nothing
  Effect.Scry {} -> Nothing
  Effect.Surveil {} -> Nothing
  Effect.Fateseal {} -> Nothing
  Effect.Clash {} -> Nothing
  Effect.AsYouCascade {} -> Nothing
  Effect.Explore {} -> Nothing
  Effect.Assemble {} -> Nothing
  Effect.Reassemble {} -> Nothing
  Effect.Crank -> Nothing
  Effect.Connive {} -> Nothing
  Effect.Discard {} -> Nothing
  Effect.LoseLife {} -> Nothing
  Effect.GainLife {} -> Nothing
  Effect.ExchangeLifeTotals _ -> Nothing
  Effect.ExchangeValues _ -> Nothing
  Effect.ExchangeZones _ -> Nothing
  Effect.ExchangeCardZones _ -> Nothing
  Effect.SetLifeTotal {} -> Nothing
  Effect.LoseGame {} -> Nothing
  Effect.WinGame {} -> Nothing
  Effect.ResetCommanderTax {} -> Nothing
  Effect.DrawGame {} -> Nothing
  Effect.ReverseTurnOrder {} -> Nothing
  Effect.RedistributeLifeTotals -> Nothing
  Effect.IncreaseSpeed {} -> Nothing
  Effect.DecreaseSpeed {} -> Nothing
  Effect.Create {} -> Nothing
  Effect.Conjure {} -> Nothing
  Effect.CreateCopy {} -> Nothing
  Effect.BecomeCopy {} -> Nothing
  Effect.CopyStackObject {} -> Nothing
  Effect.SetX {} -> Nothing
  Effect.Replace {} -> Nothing
  Effect.SkipPhase {} -> Nothing
  Effect.PreventNextDamage {} -> Nothing
  Effect.LaterPayment {} -> Nothing
  Effect.PreventAllDamage {} -> Nothing
  Effect.NextDamageInstance {} -> Nothing
  Effect.RedirectDamage {} -> Nothing
  Effect.Counter {} -> Nothing
  Effect.PutCounters {} -> Nothing
  Effect.Divide {} -> Nothing
  Effect.PutCountersFrom {} -> Nothing
  Effect.PutCounterOfEachKind {} -> Nothing
  Effect.RemoveCounters {} -> Nothing
  Effect.RemoveCountersAmong {} -> Nothing
  Effect.MoveCounters {} -> Nothing
  Effect.GainPlayerCounters {} -> Nothing
  Effect.RemovePlayerCounters {} -> Nothing
  Effect.PayAny _ -> Nothing
  Effect.ChooseNumber _ -> Nothing
  Effect.BindAmount _ -> Nothing
  Effect.BindPlayers _ -> Nothing
  Effect.BindObjects _ -> Nothing
  Effect.BindLeaders _ -> Nothing
  Effect.Tap _ -> Nothing
  Effect.Untap _ -> Nothing
  Effect.Unattach _ -> Nothing
  Effect.Detain _ -> Nothing
  Effect.Goad _ -> Nothing
  Effect.Pair _ -> Nothing
  Effect.GrantLookAtExiled _ -> Nothing
  Effect.MakePlotted _ -> Nothing
  Effect.PromoteToCommander _ -> Nothing
  Effect.MakeForetold _ -> Nothing
  Effect.MakeWarped _ -> Nothing
  Effect.DoesNotUntapNext _ -> Nothing
  Effect.ReturnDuringNextUntap _ -> Nothing
  Effect.Transform _ -> Nothing
  Effect.Convert _ -> Nothing
  Effect.Flip _ -> Nothing
  Effect.Meld {} -> Nothing
  Effect.PhaseOut _ -> Nothing
  Effect.AddPhases _ -> Nothing
  Effect.AddStep _ -> Nothing
  Effect.EndTurn -> Nothing
  Effect.EndCombatPhase -> Nothing
  Effect.GainControl {} -> Nothing
  Effect.ExchangeControl _ -> Nothing
  Effect.ArmDelayedTrigger {} -> Nothing
  Effect.AffectPlayers {} -> Nothing
  Effect.RequireBlock {} -> Nothing
  Effect.Prohibit {} -> Nothing
  Effect.ForbidAttack {} -> Nothing
  Effect.ForbidBeingBlocked {} -> Nothing
  Effect.WaiveRule {} -> Nothing
  Effect.RequireAttack {} -> Nothing
  Effect.CreateEmblem {} -> Nothing
  Effect.BecomeMonarch {} -> Nothing
  Effect.TakeTheInitiative {} -> Nothing
  Effect.Designate {} -> Nothing
  Effect.SetClassLevel {} -> Nothing
  Effect.Undesignate _ -> Nothing
  Effect.SetHalfLocked {} -> Nothing
  Effect.CounterAndMark _ -> Nothing
  Effect.BecomeProtector _ -> Nothing
  Effect.Mentor _ -> Nothing
  Effect.Exploit -> Nothing
  Effect.GiveGift -> Nothing
  Effect.ItBecomes _ -> Nothing
  Effect.ExileHaunting {} -> Nothing
  Effect.Attach _ -> Nothing
  Effect.AttachAsThoughCreature _ -> Nothing
  Effect.AttachTarget {} -> Nothing
  Effect.AttachTargetToEach {} -> Nothing
  Effect.AttachBound {} -> Nothing
  Effect.AttachAll {} -> Nothing
  Effect.PlaySubgame _ -> Nothing
  Effect.ChoosePlayer choice -> Just choice
  Effect.ChoosePlayerAtRandom _ -> Nothing
  Effect.ChooseDamageSource _ -> Nothing
  Effect.ChooseCastSpell _ -> Nothing
  Effect.ChoosePermanents _ -> Nothing
  Effect.ChooseGroup _ -> Nothing
  Effect.RollDie {} -> Nothing
  Effect.FlipCoin {} -> Nothing
  Effect.Guess {} -> Nothing
  Effect.TakeExtraTurn {} -> Nothing
  Effect.ShuffleIntoLibrary {} -> Nothing
  Effect.Ante {} -> Nothing
  Effect.PutSticker {} -> Nothing
  Effect.SetOwner {} -> Nothing
  Effect.ExchangeOwnership {} -> Nothing
  Effect.Shuffle {} -> Nothing
  Effect.OfferCast {} -> Nothing
  Effect.OfferNamedCopy {} -> Nothing
  Effect.OfferNotedCopy {} -> Nothing
  Effect.GrantPlayFromExile {} -> Nothing
  Effect.GrantCopyCast {} -> Nothing
  Effect.ForEach {} -> Nothing
  Effect.ForEachNumber {} -> Nothing
  Effect.Repeat {} -> Nothing
  Effect.RepeatIf {} -> Nothing
  Effect.Heal _ -> Nothing
  Effect.ChooseNewTargets _ -> Nothing
  Effect.ChangeTargets _ -> Nothing

-- CR 608.2c / 608.2d: what does this effect settle that a later mana addition
-- of its ability can read (Parun.Types.Settled)?
--
-- Nothing where the effect settles nothing a mana addition in the pool reads,
-- or settles it another way, so a yield reading such a slot is supplied as
-- offered, which only ever refuses a payment. Exhaustive, not over
-- Parun.Engine.Children: a classification, every arm judged by someone reading
-- it.
settles :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe Settled.Settled
settles effect = case effect of
  Effect.AddMana _ -> Nothing
  Effect.Firebend _ -> Nothing
  Effect.ActivateManaAbilities {} -> Nothing
  Effect.MoveMana {} -> Nothing
  Effect.DealDamage {} -> Nothing
  Effect.Fight {} -> Nothing
  Effect.ModifyTarget {} -> Nothing
  Effect.ChangeText {} -> Nothing
  Effect.Search {} -> Nothing
  Effect.ExileAllGraveyards -> Nothing
  Effect.Proliferate _ -> Nothing
  Effect.Rethrow -> Nothing
  Effect.RerollStoredResults _ -> Nothing
  Effect.ChooseCardName _ -> Nothing
  Effect.ChooseQuality choice -> case ChooseQuality.quality choice of
    ChosenQuality.Colors range _ among -> Just (Settled.Colors range among)
    -- No mana addition in the pool reads a quality of these.
    ChosenQuality.Subtype {} -> Nothing
    ChosenQuality.CardType {} -> Nothing
    ChosenQuality.Number {} -> Nothing
    ChosenQuality.Parity -> Nothing
    ChosenQuality.Word {} -> Nothing
    ChosenQuality.Letter -> Nothing
    ChosenQuality.ExiledCard {} -> Nothing
    ChosenQuality.CardName {} -> Nothing
  Effect.FromOutsideTheGame _ -> Nothing
  Effect.ExileThisSpell -> Nothing
  Effect.Bolster _ -> Nothing
  Effect.Adapt _ -> Nothing
  Effect.Amass _ -> Nothing
  Effect.Blight _ -> Nothing
  Effect.Earthbend _ -> Nothing
  Effect.Airbend _ -> Nothing
  Effect.Assimilate _ -> Nothing
  Effect.TemptWithTheRing -> Nothing
  Effect.OpenAttraction -> Nothing
  Effect.RollToVisit -> Nothing
  Effect.Planeswalk {} -> Nothing
  Effect.ChaosEnsues {} -> Nothing
  Effect.RollPlanarDie -> Nothing
  Effect.Abandon -> Nothing
  Effect.SetInMotion _ -> Nothing
  Effect.ClaimPrize -> Nothing
  Effect.Forage -> Nothing
  Effect.Populate _ -> Nothing
  Effect.TimeTravel -> Nothing
  Effect.Recruit -> Nothing
  Effect.Discover _ -> Nothing
  Effect.Learn -> Nothing
  Effect.Cloak {} -> Nothing
  Effect.ManifestDread {} -> Nothing
  Effect.Venture {} -> Nothing
  Effect.ExileHandThenDraw -> Nothing
  Effect.Note {} -> Nothing
  Effect.PlayerSacrifices {} -> Nothing
  Effect.Vote {} -> Nothing
  Effect.Bid {} -> Nothing
  Effect.RestartGame _ -> Nothing
  Effect.ControlPlayerNext _ -> Nothing
  Effect.ControlPlayerThisResolution _ -> Nothing
  Effect.Destroy {} -> Nothing
  Effect.Sacrifice _ -> Nothing
  Effect.TurnFaceDown _ -> Nothing
  Effect.TurnFaceUp _ -> Nothing
  Effect.RemoveFromCombat _ -> Nothing
  Effect.BlockAttacker _ -> Nothing
  Effect.ReselectAttack _ -> Nothing
  Effect.JoinAttack _ -> Nothing
  Effect.BecomesBlocked _ -> Nothing
  Effect.SwitchBlockers _ -> Nothing
  Effect.ExchangeBlocks _ -> Nothing
  Effect.MoveToZone move -> fmap (\slot -> Settled.Objects slot (MoveToZone.ref move) False) (MoveToZone.slot move)
  Effect.Draw {} -> Nothing
  Effect.Mill {} -> Nothing
  Effect.Reveal (Reveal.MkReveal ref slot _) -> fmap (\named -> Settled.Objects named ref True) slot
  Effect.LookAt (LookAt.MkLookAt ref slot _) -> Just (Settled.Objects slot ref False)
  Effect.Arrange {} -> Nothing
  Effect.Scry {} -> Nothing
  Effect.Surveil {} -> Nothing
  Effect.Fateseal {} -> Nothing
  Effect.Clash {} -> Nothing
  Effect.AsYouCascade {} -> Nothing
  Effect.Explore {} -> Nothing
  Effect.Assemble {} -> Nothing
  Effect.Reassemble {} -> Nothing
  Effect.Crank -> Nothing
  Effect.Connive {} -> Nothing
  Effect.Discard subject -> case subject of
    Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard player (AnyNumberMatching.MkAnyNumberMatching filter_ atMost) discarded) ->
      fmap (\named -> Settled.Objects named (ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand player filter_ (HowMany.UpTo atMost) Nothing)) False) discarded
    -- No mana addition in the pool reads a slot either of these binds.
    Discard.Counted {} -> Nothing
    Discard.These {} -> Nothing
  Effect.LoseLife {} -> Nothing
  Effect.GainLife {} -> Nothing
  Effect.ExchangeLifeTotals _ -> Nothing
  Effect.ExchangeValues _ -> Nothing
  Effect.ExchangeZones _ -> Nothing
  Effect.ExchangeCardZones _ -> Nothing
  Effect.SetLifeTotal {} -> Nothing
  Effect.LoseGame {} -> Nothing
  Effect.WinGame {} -> Nothing
  Effect.ResetCommanderTax {} -> Nothing
  Effect.DrawGame {} -> Nothing
  Effect.ReverseTurnOrder {} -> Nothing
  Effect.RedistributeLifeTotals -> Nothing
  Effect.IncreaseSpeed {} -> Nothing
  Effect.DecreaseSpeed {} -> Nothing
  Effect.Create {} -> Nothing
  Effect.Conjure {} -> Nothing
  Effect.CreateCopy {} -> Nothing
  Effect.BecomeCopy {} -> Nothing
  Effect.CopyStackObject {} -> Nothing
  Effect.SetX {} -> Nothing
  Effect.Replace {} -> Nothing
  Effect.SkipPhase {} -> Nothing
  Effect.PreventNextDamage {} -> Nothing
  Effect.LaterPayment {} -> Nothing
  Effect.PreventAllDamage {} -> Nothing
  Effect.NextDamageInstance {} -> Nothing
  Effect.RedirectDamage {} -> Nothing
  Effect.Counter {} -> Nothing
  Effect.PutCounters put -> Just (Settled.CountersPut put)
  Effect.Divide {} -> Nothing
  Effect.PutCountersFrom {} -> Nothing
  Effect.PutCounterOfEachKind {} -> Nothing
  Effect.RemoveCounters removal -> Just (Settled.CountersRemoved removal)
  Effect.RemoveCountersAmong {} -> Nothing
  Effect.MoveCounters {} -> Nothing
  Effect.GainPlayerCounters {} -> Nothing
  Effect.RemovePlayerCounters {} -> Nothing
  Effect.PayAny _ -> Nothing
  Effect.ChooseNumber _ -> Nothing
  Effect.BindAmount _ -> Nothing
  Effect.BindPlayers _ -> Nothing
  Effect.BindObjects payload -> Just (Settled.Objects (BindObjects.slot payload) (BindObjects.objects payload) False)
  Effect.BindLeaders _ -> Nothing
  Effect.Tap _ -> Nothing
  Effect.Untap _ -> Nothing
  Effect.Unattach _ -> Nothing
  Effect.Detain _ -> Nothing
  Effect.Goad _ -> Nothing
  Effect.Pair _ -> Nothing
  Effect.GrantLookAtExiled _ -> Nothing
  Effect.MakePlotted _ -> Nothing
  Effect.PromoteToCommander _ -> Nothing
  Effect.MakeForetold _ -> Nothing
  Effect.MakeWarped _ -> Nothing
  Effect.DoesNotUntapNext _ -> Nothing
  Effect.ReturnDuringNextUntap _ -> Nothing
  Effect.Transform _ -> Nothing
  Effect.Convert _ -> Nothing
  Effect.Flip _ -> Nothing
  Effect.Meld {} -> Nothing
  Effect.PhaseOut _ -> Nothing
  Effect.AddPhases _ -> Nothing
  Effect.AddStep _ -> Nothing
  Effect.EndTurn -> Nothing
  Effect.EndCombatPhase -> Nothing
  Effect.GainControl {} -> Nothing
  Effect.ExchangeControl _ -> Nothing
  Effect.ArmDelayedTrigger {} -> Nothing
  Effect.AffectPlayers {} -> Nothing
  Effect.RequireBlock {} -> Nothing
  Effect.Prohibit {} -> Nothing
  Effect.ForbidAttack {} -> Nothing
  Effect.ForbidBeingBlocked {} -> Nothing
  Effect.WaiveRule {} -> Nothing
  Effect.RequireAttack {} -> Nothing
  Effect.CreateEmblem {} -> Nothing
  Effect.BecomeMonarch {} -> Nothing
  Effect.TakeTheInitiative {} -> Nothing
  Effect.Designate {} -> Nothing
  Effect.SetClassLevel {} -> Nothing
  Effect.Undesignate _ -> Nothing
  Effect.SetHalfLocked {} -> Nothing
  Effect.CounterAndMark _ -> Nothing
  Effect.BecomeProtector _ -> Nothing
  Effect.Mentor _ -> Nothing
  Effect.Exploit -> Nothing
  Effect.GiveGift -> Nothing
  Effect.ItBecomes _ -> Nothing
  Effect.ExileHaunting {} -> Nothing
  Effect.Attach _ -> Nothing
  Effect.AttachAsThoughCreature _ -> Nothing
  Effect.AttachTarget {} -> Nothing
  Effect.AttachTargetToEach {} -> Nothing
  Effect.AttachBound {} -> Nothing
  Effect.AttachAll {} -> Nothing
  Effect.PlaySubgame _ -> Nothing
  Effect.ChoosePlayer _ -> Nothing
  Effect.ChoosePlayerAtRandom _ -> Nothing
  Effect.ChooseDamageSource _ -> Nothing
  Effect.ChooseCastSpell _ -> Nothing
  Effect.ChoosePermanents _ -> Nothing
  Effect.ChooseGroup _ -> Nothing
  Effect.RollDie {} -> Nothing
  Effect.FlipCoin {} -> Nothing
  Effect.Guess {} -> Nothing
  Effect.TakeExtraTurn {} -> Nothing
  Effect.ShuffleIntoLibrary {} -> Nothing
  Effect.Ante {} -> Nothing
  Effect.PutSticker put -> Just (Settled.StickerPut put)
  Effect.SetOwner {} -> Nothing
  Effect.ExchangeOwnership {} -> Nothing
  Effect.Shuffle {} -> Nothing
  Effect.OfferCast {} -> Nothing
  Effect.OfferNamedCopy {} -> Nothing
  Effect.OfferNotedCopy {} -> Nothing
  Effect.GrantPlayFromExile {} -> Nothing
  Effect.GrantCopyCast {} -> Nothing
  Effect.ForEach {} -> Nothing
  Effect.ForEachNumber {} -> Nothing
  Effect.Repeat {} -> Nothing
  Effect.RepeatIf {} -> Nothing
  Effect.Heal _ -> Nothing
  Effect.ChooseNewTargets _ -> Nothing
  Effect.ChangeTargets _ -> Nothing

-- The slot an effect settles (settles): Right is exactly the objects an
-- ObjectRef names, and whether it reveals them (CR 701.20a); Left is a number,
-- at most what a quantity measures. Read by Mana.manaSuppliesGiven, which prices
-- a mana ability's yield reading that slot before the ability is activated
-- (Sacellum Godspeaker's "Add {G} for each card revealed this way"), and by
-- Production.settledCaps, for CR 106.7.
slotSettled :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe (SlotName.SlotName, Either Quantity.Quantity (ObjectRef.ObjectRef, Bool))
slotSettled effect = case settles effect of
  Just (Settled.Objects slot ref revealed) -> Just (slot, Right (ref, revealed))
  Just (Settled.CountersRemoved removal) -> fmap (\named -> (named, Left (RemoveCounters.quantity removal))) (RemoveCounters.tally removal)
  Just (Settled.Colors _ _) -> Nothing
  Just (Settled.CountersPut _) -> Nothing
  Just (Settled.StickerPut _) -> Nothing
  Nothing -> Nothing

-- CR 119.3: could this effect of a mana ability raise a life total
-- (Pristine Talisman)?
gainsLife :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
gainsLife effect = case effect of
  Effect.GainLife {} -> True
  _ -> False

-- CR 605.1a's library clause, asked of one effect: does it move a card to or
-- from a library?
--
-- WITHIN a library is neither "to" nor "from" one, so Scry and Fateseal answer
-- False (CR 701.22, 701.29). Surveil and Explore answer True because both have
-- a branch that takes the card OUT (CR 701.25a, CR 701.44a), and CR 605.1a's
-- test is what the effect may do. Exhaustive, not over Parun.Engine.Children: a
-- classification, every arm judged by someone reading it.
movesLibraryCard :: Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
movesLibraryCard effect = case effect of
  -- CR 121.1: a draw takes the top card of a library into a hand.
  Effect.Draw {} -> True
  -- CR 701.17a: milling puts cards from the top of a library into a graveyard.
  Effect.Mill {} -> True
  -- CR 701.20a's reveal moves nothing (CR 701.20b) -- the look below without
  -- even the binding.
  Effect.Reveal {} -> False
  -- CR 701.20e's look moves nothing at all (CR 701.20b), which is Scry's answer
  -- below and one step shorter: it does not even reorder the library.
  Effect.LookAt {} -> False
  -- CR 701.25a's surveil may put the looked-at cards into a graveyard.
  Effect.Surveil {} -> True
  -- CR 401.4's arrangement rewrites one library's order and moves nothing.
  Effect.Arrange {} -> False
  -- CR 701.44a's explore reveals the top card and may put it into a hand or a
  -- graveyard.
  Effect.Explore {} -> True
  -- CR 701.50d's connive draws cards, CR 121.1's move out of a library.
  Effect.Connive {} -> True
  -- CR 701.23a searches a zone -- Parun.Types.Search names which zones and whose,
  -- and its SearchDestination is where the found card goes. Every zone it can
  -- name is one this asks about, so the answer does not depend on Search.zones. A search finding nothing moves nothing, which CR 605.1a's "don't
  -- move any card" tolerates no better than a mode that adds no mana defeats
  -- "could add mana".
  Effect.Search {} -> True
  -- Both halves of its name: cards go INTO a library.
  Effect.ShuffleIntoLibrary {} -> True
  -- CR 407.4: never INTO a library; out of one where the ref reaches it.
  Effect.Ante (Ante.MkAnte _ ref _) -> refReachesLibrary ref
  -- CR 123.3: a sticker moves nothing.
  Effect.PutSticker {} -> False
  -- CR 108.3: an ownership write moves no card at all.
  Effect.SetOwner {} -> False
  -- CR 108.3: nor does a trade of owners.
  Effect.ExchangeOwnership {} -> False
  -- CR 701.12d: each card goes to the other's zone, so a library is reached
  -- exactly when one side names a card in one.
  Effect.ExchangeCardZones x -> refReachesLibrary (ExchangeCardZones.one x) || refReachesLibrary (ExchangeCardZones.other x)
  -- CR 701.24a randomises a library WITHIN itself, which is Scry's and Fateseal's
  -- answer above: no card crosses the zone's boundary in either direction.
  Effect.Shuffle {} -> False
  -- The draw half.
  Effect.ExileHandThenDraw -> True
  Effect.Note {} -> False
  -- CR 728.2 / 103.3: every card involved in the restarted game is in the new
  -- game, which starts by shuffling each player's deck into their library.
  Effect.RestartGame _ -> True
  -- CR 730.2: as a subgame starts, "each player takes all the cards in their
  -- main-game library, moves them to their subgame library, and shuffles them".
  Effect.PlaySubgame _ -> True
  -- Reads its payload, as the Meld and Conjure arms below do: the opcode is the
  -- general zone change and only its ZONES answer the question. Three ways to
  -- touch a library: arriving in one, being named as leaving one (CR 113.6m's
  -- origin), or being referred to by position in one.
  Effect.MoveToZone (MoveToZone.MkMoveToZone ref zone _ _ origin _ _ _) ->
    zone == Zone.Library || origin == Just Zone.Library || refReachesLibrary ref
  -- CR 701.42a's destination is the battlefield, so the "to" half is never a
  -- library; the "from" half is wherever the named cards are, which is the same
  -- question the ref asks above.
  Effect.Meld (Meld.MkMeld ref _ _) -> refReachesLibrary ref
  Effect.AddMana _ -> False
  Effect.Firebend _ -> False
  Effect.ActivateManaAbilities {} -> False
  Effect.MoveMana {} -> False
  Effect.DealDamage (DealDamage.MkDealDamage {}) -> False
  Effect.Fight {} -> False
  Effect.ModifyTarget {} -> False
  Effect.ChangeText {} -> False
  Effect.ExileAllGraveyards -> False
  Effect.Proliferate _ -> False
  Effect.Rethrow -> False
  Effect.RerollStoredResults _ -> False
  Effect.ChooseCardName _ -> False
  Effect.ChooseQuality _ -> False
  -- CR 400.11: the card comes from OUTSIDE THE GAME, which is not a zone at all
  -- and so is not a library. CR 605.1a's fourth clause asks about libraries, and
  -- this effect moves no card to or from one.
  Effect.FromOutsideTheGame _ -> False
  -- CR 608.2n: the stack to exile, neither of which is a library.
  Effect.ExileThisSpell -> False
  Effect.Bolster _ -> False
  Effect.Adapt _ -> False
  Effect.Amass _ -> False
  Effect.Blight _ -> False
  Effect.Earthbend _ -> False
  Effect.Airbend _ -> False
  Effect.Assimilate _ -> False
  Effect.TemptWithTheRing -> False
  Effect.OpenAttraction -> False
  Effect.RollToVisit -> False
  Effect.Assemble {} -> False
  Effect.Reassemble {} -> False
  Effect.Crank -> False
  Effect.Planeswalk {} -> False
  Effect.ChaosEnsues {} -> False
  Effect.RollPlanarDie -> False
  Effect.Abandon -> False
  Effect.SetInMotion _ -> False
  Effect.ClaimPrize -> False
  Effect.Forage -> False
  Effect.Populate _ -> False
  Effect.TimeTravel -> False
  -- CR 701.70a's first sentence is a draw, which Effect.Draw's arm above already
  -- makes a library move; an ability that recruits is no mana ability.
  Effect.Recruit -> True
  -- CR 701.57a exiles from the library and puts cards back on its bottom.
  Effect.Discover _ -> True
  -- CR 701.48a's middle sentence is a draw, which Effect.Draw's arm above
  -- already makes a library move; an ability that learns is no mana ability.
  Effect.Learn -> True
  -- Cloaking puts a card onto the battlefield (CR 701.58a): off the top of a
  -- library when no cards are named, else from wherever the ref reaches.
  Effect.Cloak cloak -> maybe True refReachesLibrary (Cloak.cards cloak)
  -- CR 701.62a manifests a library card and bins the rest.
  Effect.ManifestDread {} -> True
  Effect.Venture {} -> False
  Effect.PlayerSacrifices {} -> False
  Effect.Vote {} -> False
  Effect.Bid {} -> False
  Effect.ControlPlayerNext _ -> False
  Effect.ControlPlayerThisResolution _ -> False
  Effect.Destroy {} -> False
  Effect.Sacrifice _ -> False
  Effect.TurnFaceDown _ -> False
  Effect.TurnFaceUp _ -> False
  Effect.RemoveFromCombat _ -> False
  Effect.BlockAttacker _ -> False
  Effect.ReselectAttack _ -> False
  Effect.JoinAttack _ -> False
  Effect.BecomesBlocked _ -> False
  Effect.SwitchBlockers _ -> False
  Effect.ExchangeBlocks _ -> False
  -- CR 701.22 and CR 701.29 rearrange a library's own cards; nothing enters or
  -- leaves it.
  Effect.Scry {} -> False
  Effect.Fateseal {} -> False
  -- CR 701.30a's second sentence moves the revealed card WITHIN the library, top
  -- to bottom, which is Scry's and Fateseal's answer above and for their reason.
  Effect.Clash {} -> False
  Effect.AsYouCascade {} -> False
  Effect.Discard {} -> False
  Effect.LoseLife {} -> False
  Effect.GainLife {} -> False
  Effect.ExchangeLifeTotals _ -> False
  Effect.ExchangeValues _ -> False
  -- A library exchange takes every card out of that library and puts the other
  -- zone's cards into it.
  Effect.ExchangeZones x ->
    let (one, other) = ZonePair.zones (ExchangeZones.zones x)
     in one == Zone.Library || other == Zone.Library
  Effect.SetLifeTotal {} -> False
  Effect.LoseGame {} -> False
  Effect.WinGame {} -> False
  Effect.ResetCommanderTax {} -> False
  Effect.DrawGame {} -> False
  Effect.ReverseTurnOrder {} -> False
  Effect.RedistributeLifeTotals -> False
  Effect.IncreaseSpeed {} -> False
  Effect.DecreaseSpeed {} -> False
  -- A token is created rather than moved, and CR 111.1 puts it straight onto the
  -- battlefield.
  Effect.Create {} -> False
  -- A READING: conjure is digital-only, so no rule says whether it "moves" a
  -- card. Answered by the DESTINATION, because CR 605.1a's clause is about a
  -- library being one end of the arrival:
  -- docs/synthetic-readings/whether-conjuring-into-a-library-is-a-library-move-for-a-mana-ability.md.
  -- The scenario "CR 605.1a conjuring into a library keeps an ability that adds
  -- mana off the mana path" proves it on Synthetic Seeded Grove.
  Effect.Conjure (Conjure.MkConjure _ _ _ _ destination _ _) -> case destination of
    ConjureDestination.Hand -> False
    ConjureDestination.Library _ -> True
    ConjureDestination.Graveyard -> False
    ConjureDestination.Battlefield _ -> False
    ConjureDestination.Exile -> False
  Effect.CreateCopy {} -> False
  -- CR 707.4 says so in as many words: the permanent remains on the
  -- battlefield, so no card moves out of a library or anywhere else.
  Effect.BecomeCopy {} -> False
  -- CR 707.10's copy is put onto the stack, not moved there from a zone, and it
  -- is no card at all (CR 112.1a).
  Effect.CopyStackObject {} -> False
  Effect.SetX {} -> False
  Effect.Replace {} -> False
  Effect.SkipPhase {} -> False
  -- CR 615.5's rider is not descended into, the same stop `manaProduced` makes:
  -- this asks what the effect ITSELF does, and Resolve.runPreventionRider runs
  -- the rider against the effect's own source, later, rather than as part of
  -- this ability.
  Effect.PreventNextDamage {} -> False
  Effect.LaterPayment {} -> False
  Effect.PreventAllDamage {} -> False
  Effect.NextDamageInstance {} -> False
  Effect.RedirectDamage {} -> False
  -- CR 701.6: a countered spell goes to its owner's GRAVEYARD.
  Effect.Counter {} -> False
  Effect.PutCounters {} -> False
  Effect.Divide {} -> False
  Effect.PutCountersFrom {} -> False
  Effect.PutCounterOfEachKind {} -> False
  Effect.RemoveCounters {} -> False
  Effect.RemoveCountersAmong {} -> False
  Effect.MoveCounters {} -> False
  Effect.GainPlayerCounters {} -> False
  Effect.RemovePlayerCounters {} -> False
  Effect.PayAny _ -> False
  Effect.ChooseNumber _ -> False
  Effect.BindAmount _ -> False
  Effect.BindPlayers _ -> False
  Effect.BindObjects _ -> False
  Effect.BindLeaders _ -> False
  Effect.Tap _ -> False
  Effect.Untap _ -> False
  Effect.Unattach _ -> False
  Effect.Detain _ -> False
  Effect.Goad _ -> False
  Effect.Pair _ -> False
  Effect.GrantLookAtExiled _ -> False
  Effect.MakePlotted _ -> False
  Effect.PromoteToCommander _ -> False
  Effect.MakeForetold _ -> False
  Effect.MakeWarped _ -> False
  Effect.DoesNotUntapNext _ -> False
  Effect.ReturnDuringNextUntap _ -> False
  Effect.Transform _ -> False
  Effect.Convert _ -> False
  Effect.Flip _ -> False
  Effect.PhaseOut _ -> False
  -- CR 500.8 / 504.1: the added phases bring their own turn-based actions, and a
  -- draw step's draw is one of those rather than an effect of this ability. Same for
  -- the extra turn below.
  Effect.AddPhases _ -> False
  Effect.AddStep _ -> False
  Effect.EndTurn -> False
  Effect.EndCombatPhase -> False
  Effect.TakeExtraTurn {} -> False
  Effect.GainControl (GainControl.MkGainControl {}) -> False
  Effect.ExchangeControl _ -> False
  -- The armed ability is a SEPARATE ability (CR 603.7a), so what it later does
  -- is not this effect's doing. The monarch's draw below is a separate triggered
  -- ability for the same reason (CR 726.2).
  Effect.ArmDelayedTrigger {} -> False
  Effect.BecomeMonarch {} -> False
  Effect.TakeTheInitiative {} -> False
  -- Every Parun.Types.PlayerEffect is a continuous modification of what a player
  -- may do; none moves a card.
  Effect.AffectPlayers {} -> False
  Effect.RequireBlock {} -> False
  Effect.Prohibit {} -> False
  Effect.ForbidAttack {} -> False
  Effect.ForbidBeingBlocked {} -> False
  Effect.WaiveRule {} -> False
  Effect.RequireAttack {} -> False
  Effect.CreateEmblem {} -> False
  Effect.Designate (Designate.MkDesignate {}) -> False
  Effect.SetClassLevel (SetClassLevel.MkSetClassLevel _ _) -> False
  Effect.Undesignate _ -> False
  Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked {}) -> False
  Effect.CounterAndMark _ -> False
  Effect.BecomeProtector _ -> False
  Effect.Mentor _ -> False
  Effect.Exploit -> False
  Effect.GiveGift -> False
  Effect.ItBecomes _ -> False
  Effect.ExileHaunting {} -> False
  Effect.Attach _ -> False
  Effect.AttachAsThoughCreature _ -> False
  Effect.AttachTarget {} -> False
  Effect.AttachTargetToEach {} -> False
  Effect.AttachBound {} -> False
  Effect.AttachAll {} -> False
  Effect.ChoosePlayer _ -> False
  Effect.ChoosePlayerAtRandom _ -> False
  Effect.ChooseDamageSource _ -> False
  Effect.ChooseCastSpell _ -> False
  Effect.ChoosePermanents _ -> False
  Effect.ChooseGroup _ -> False
  Effect.RollDie {} -> False
  Effect.FlipCoin {} -> False
  Effect.Guess {} -> False
  -- The card is wherever the slot bound it, which the opcode itself never
  -- states. Djinn of Wishes' is on a library, which CR 605.1a would count; no
  -- ability in the pool both adds mana and makes that offer.
  Effect.OfferCast {} -> False
  -- Its copy is minted outside the game, never in a library.
  Effect.OfferNamedCopy {} -> False
  Effect.OfferNotedCopy {} -> False
  -- Writes a permission onto objects an earlier effect already placed, and moves
  -- nothing itself.
  Effect.GrantPlayFromExile {} -> False
  Effect.GrantCopyCast {} -> False
  -- Descended into for `manaProduced`'s reason: rule 608.2f's body runs as part
  -- of THIS effect.
  Effect.ForEach loop -> Foldable.any movesLibraryCard (Children.loopBodies loop)
  Effect.ForEachNumber (ForEachNumber.MkForEachNumber _ _ body _ _) -> Foldable.any movesLibraryCard body
  Effect.Repeat (Repeat.MkRepeat _ body ifDone _ _ ifAgain _ _) -> Foldable.any movesLibraryCard (body <> ifDone <> ifAgain)
  Effect.RepeatIf (RepeatIf.MkRepeatIf process _ ifHolds _) -> Foldable.any movesLibraryCard (process <> ifHolds)
  Effect.Heal _ -> False
  Effect.ChooseNewTargets _ -> False
  Effect.ChangeTargets _ -> False

-- Which zone an ObjectRef reaches, asked of libraries alone: does the ref name
-- cards that may be IN one? movesLibraryCard's shared half, since CR 605.1a's
-- fourth clause is about the cards an effect moves and two opcodes name theirs
-- the same way -- Effect.MoveToZone, whose own zones answer for the destination,
-- and Effect.Meld, whose destination is fixed at the battlefield.
refReachesLibrary :: ObjectRef.ObjectRef -> Bool
refReachesLibrary ref = case ref of
  -- A library's top, and not a side deck's: no side deck is a library.
  ObjectRef.TopOfLibrary top -> Maybe.isNothing (TopOfLibrary.deck top)
  -- The arm above's reason: the cards are named by their POSITION in a
  -- library, whatever ends the walk that finds them.
  ObjectRef.TopOfLibraryUntil walk -> Maybe.isNothing (TopOfLibraryUntil.deck walk)
  -- TRUE over a library, FALSE over a hand, RandomCard's answer below: CR
  -- 605.1a's fourth clause asks whether the effect moves a card to or from a
  -- LIBRARY. The TRUE is a regression fence rather than a proven line: rule
  -- 605.1a classifies ACTIVATED abilities, and every library printing of this
  -- arm puts it under a triggered ability or a spell, so no card in the pool can
  -- tell True from False here. Kept because the rule states it.
  ObjectRef.EachCardInHiddenZone sweep -> case EachCardInHiddenZone.zone sweep of
    HiddenZone.Hand -> False
    HiddenZone.Library -> True
  -- TRUE for the arm above's library reason, among the other zones it names; a
  -- regression fence for the same reason too.
  ObjectRef.EachCard _ -> True
  ObjectRef.InSlot _ -> False
  ObjectRef.EachMatching _ -> False
  ObjectRef.EachCardInGraveyard {} -> False
  ObjectRef.EachCardInYourHand -> False
  ObjectRef.EachCardInExiledPile _ -> False
  ObjectRef.EachCardEncodedOnSource {} -> False
  ObjectRef.EachSpell _ -> False
  ObjectRef.EachAbility _ -> False
  ObjectRef.EachOnStack _ -> False
  ObjectRef.Players _ -> False
  ObjectRef.ChosenCardInGraveyard {} -> False
  -- FALSE: the position is in a GRAVEYARD, so the ref itself reaches no library.
  -- Soldevi Digger's own ability still answers True through the MoveToZone's
  -- DESTINATION, which is where "on the bottom of your library" is said.
  ObjectRef.TopOfGraveyard _ -> False
  ObjectRef.ChosenCardInHand {} -> False
  -- TRUE, and the second arm that answers so: a group a look or a reveal
  -- bound is still in the LIBRARY it was shown from (CR 701.20b), so
  -- Commune with the Gods' move takes a card out of one while naming
  -- neither the zone nor a position in it. CR 605.1a asks what the effect
  -- MAY do rather than where one board's group happens to sit, and a group
  -- bound by a mill -- already in a graveyard -- cannot make the answer No.
  ObjectRef.ChosenCardFromAmong {} -> True
  -- TRUE for the arm above's reason, unchanged by taking every match
  -- instead of one: the group a look or a reveal bound is still in the
  -- library it was shown from (CR 701.20b).
  ObjectRef.EachCardFromAmong {} -> True
  -- FALSE over a hand, ChosenCardInHand's answer; TRUE over a library,
  -- TopOfLibrary's: seek names cards IN a library. The second is a regression
  -- fence: no seek in the pool could add mana, so CR 605.1a's second clause
  -- already answers for it.
  ObjectRef.RandomCard random -> case RandomCard.zone random of
    HiddenZone.Hand -> False
    HiddenZone.Library -> True
  -- FALSE for ChosenCardInGraveyard's reason: the position is in a GRAVEYARD, so
  -- the ref itself reaches no library.
  ObjectRef.RandomCardInGraveyard _ -> False
  -- Whatever the pool it draws from reaches.
  ObjectRef.OneAmong _ inner -> refReachesLibrary inner
  -- The battlefield, the arm this one offers a subset of: EachMatching's
  -- answer, unchanged by a chooser standing between the sweep and the set.
  ObjectRef.ChosenPermanents _ -> False
  -- The battlefield again: what is attached to a permanent is a permanent.
  ObjectRef.AttachedToBound _ -> False
  ObjectRef.AttackedBy _ -> False
  -- What an enchant ability allows (CR 702.5a): no printed one names a library card.
  ObjectRef.HostOfBound _ -> False
  -- A player, in no zone.
  ObjectRef.LastDamagerController _ -> False
  -- The sources as they dealt the damage, followed into no zone (CR 400.7).
  ObjectRef.DamageSourcesThisTurn _ -> False
  -- TRUE: the object followed may be in a library by now.
  ObjectRef.FromAnywhere _ -> True
  -- What it names as the grant applies, a library card or not.
  ObjectRef.AtGrant inner -> refReachesLibrary inner
  -- A library's order is hidden (CR 401.2), so a card there is never followed by id.
  ObjectRef.Specific _ -> False
  ObjectRef.AllOf refs -> Foldable.any refReachesLibrary refs
