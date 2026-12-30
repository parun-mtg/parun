{-# LANGUAGE Safe #-}

-- CR 113.6: which zones an ACTIVATED ability functions from, and CR 702.178b's
-- question of where a grant of one functions.
--
-- Below Parun.Engine.Projection.View, whose builder asks it of an "as long as"
-- grant (ActivatedAbility.condition), so nothing here can import
-- Parun.Engine.Activatable or Parun.Engine.Cost.
module Parun.Engine.AbilityZone where

import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.EffectZone as EffectZone
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone

-- CR 113.6m: the zones an ability whose cost or effect moves the object it's on
-- out of a particular zone functions in. Nothing for one that specifies
-- neither, which leaves CR 113.6's own default.
--
-- costZones below reads the cost's half and Parun.Engine.EffectZone the
-- effect's, over every mode (CR 700.2), and every answer is conjoined: an
-- ability whose cost and effect name different zones functions in neither,
-- which the scenario "CR 113.6m an ability whose cost and effect name different
-- zones functions in neither" proves on Synthetic Errant Courier.
--
-- This is the ACTIVATED reading; Parun.Engine.Event.Trigger.zonesFunctionedIn
-- is the triggered one.
--
-- CR 113.6m's "a previous part of its cost or effect specifies that the object
-- is put into that zone" clause can cancel no answer this fold gives: CR 400.7
-- mints a fresh id on every zone change, so a later part has to name the
-- ARRIVAL, and this caller gives Parun.Engine.EffectZone the reserved source
-- slot alone. A card whose later part moved that slot out of a zone an earlier
-- part put it into would refute this; see #2501.
--
-- CR 113.6m's final sentence is read by Parun.Engine.EffectZone's
-- ArmDelayedTrigger arm off the `delayed` map. A regression fence here; it is
-- proved through the TRIGGERED reading, on Prized Amalgam in
-- Parun.ZoneTriggerSpec.
--
-- CR 113.6b answers first: a keyword whose rule names its zones
-- (Keyword.statedZones), such as CR 702.57a's forecast. A stated restriction
-- (restrictionZones below) is one more clause of the conjunction.
--
-- CR 613.1f: an ability acquired from a lending card arms that card's delayed
-- ability of a name (Binding.delayedAsRead). A regression fence here.
zonesFunctionedIn :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe (Set.Set Zone.Zone)
zonesFunctionedIn declared ability =
  case foldMap Keyword.statedZones (ActivatedAbility.keyword ability) of
    stated
      | not (Set.null stated) -> Just stated
      | otherwise ->
          EffectZone.conjoin $
            Maybe.mapMaybe restrictionZones (ActivatedAbility.restrictions ability)
              <> EffectZone.onlyIn
                ( costZones (ActivatedAbility.cost ability)
                    <> foldMap
                      -- CR 113.7's source slot ALONE is "the object it's on" here: an
                      -- activation is not an event, so Parun.Engine.Event.Binding.eventBindings
                      -- never runs for one and CR 400.7e's `became` names nothing.
                      (EffectZone.zonesFunctionedFrom (Set.singleton Binding.triggerSource) (Binding.delayedAsRead (ActivatedAbility.name ability) declared))
                      (Modal.allEffects (ActivatedAbility.modal ability))
                )

-- CR 113.6m's "functions only in that zone", asked of one zone: does this
-- ability function from there? For an ability that names no zone at all, only
-- `home`: the battlefield, CR 113.6's default, or the command zone for an object
-- CR 113.6p names (Parun.Engine.Vanguard.homeZoneOf).
functionsIn :: Zone.Zone -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Zone.Zone -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
functionsIn home delayed zone ability = case zonesFunctionedIn delayed ability of
  Nothing -> zone == home
  Just named -> Set.member zone named

-- CR 113.6b: a restriction stating the zones its ability's own object must be in
-- -- Q, Stacking the Deck's grant, "Activate only ... if this card is exiled"
-- -- states the zones the ability functions in. Nothing for one stating none.
restrictionZones :: ActivationRestriction.ActivationRestriction -> Maybe (Set.Set Zone.Zone)
restrictionZones restriction = case restriction of
  ActivationRestriction.OnlyIf condition -> conditionZones condition
  _ -> Nothing

-- Only the bare "this object is there" count states a zone: Ancient Hellkite's
-- "only if this creature is attacking" asks a further fact of a permanent, and
-- states none beyond CR 113.6's default. An `Any` states every zone its members
-- do -- Skyblade's Boon's "on the battlefield or in your graveyard" -- and none
-- if one of them states none, since that one can hold in any zone.
conditionZones :: Condition.Condition -> Maybe (Set.Set Zone.Zone)
conditionZones condition = case condition of
  Condition.Compares
    Compares.MkCompares
      { Compares.measured =
          Quantity.Count
            Count.MkCount
              { Count.filter = Filter.IsSource,
                Count.scope = Scope.InZone InZone.MkInZone {InZone.zone = zone},
                Count.aggregation = Aggregation.Members
              },
        Compares.comparison = Comparison.AtLeast,
        Compares.threshold = Quantity.Literal 1
      } -> Just (Set.singleton zone)
  Condition.Any conditions -> fmap Set.unions (traverse conditionZones conditions)
  _ -> Nothing

-- CR 113.6m's COST half: every component's zone, and empty when the cost names
-- none. SacrificeThis names none, CR 113.6 already having the object on the
-- battlefield.
costZones :: Cost.Cost Keyword.Type.Keyword -> Set.Set Zone.Zone
costZones cost = foldMap (foldMap Set.singleton . zoneOfComponent) (Cost.components cost)

zoneOfComponent :: CostComponent.CostComponent Keyword.Type.Keyword -> Maybe Zone.Zone
zoneOfComponent component = case component of
  -- CR 702.29a's "Discard this card": the hand, where cycling functions.
  -- LOAD-BEARING since CR 702.29b and CR 702.77b put the minted cycling and
  -- reinforce abilities into the projection for every zone -- this is what keeps
  -- a Rustic Clachan on the battlefield from offering its reinforce ability.
  CostComponent.DiscardThis _ -> Just Zone.Hand
  -- CR 113.6j rather than 113.6m: the reveal moves nothing, but it cannot be paid
  -- while the card is on the battlefield, so the ability functions where it can
  -- be, the hand (Tetzimoc, Primal Death).
  CostComponent.RevealThis -> Just Zone.Hand
  -- Off the battlefield, Nothing for SacrificeThis' reason below.
  CostComponent.MoveThisFrom move -> case MoveThisFrom.zone move of
    Zone.Battlefield -> Nothing
    zone -> Just zone
  CostComponent.TapThis -> Nothing
  CostComponent.UntapThis -> Nothing
  CostComponent.ExertThis -> Nothing
  -- CR 113.6m again, and Nothing for SacrificeThis' reason above: it moves the
  -- object off the BATTLEFIELD, where CR 113.6's default already had it, so
  -- naming the zone would be redundant rather than wrong. A FENCE and not proven
  -- behaviour, for exactly that reason -- answering Just Zone.Battlefield leaves
  -- the suite green, the two readings agreeing wherever CR 113.6's default holds.
  CostComponent.ReturnThis -> Nothing
  CostComponent.SacrificeThis -> Nothing
  CostComponent.PayLife _ -> Nothing
  CostComponent.PayComputedLife _ -> Nothing
  CostComponent.Sacrifice {} -> Nothing
  -- These tap permanents that stay on the battlefield, so nothing moves out of
  -- any zone and CR 113.6's default stands.
  CostComponent.TapForTotalPower {} -> Nothing
  CostComponent.TapPermanents {} -> Nothing
  -- Nothing, and NOT Just Zone.Battlefield: CR 113.6m is about an ability that
  -- moves THE OBJECT IT'S ON, and this moves OTHER permanents.
  CostComponent.ReturnPermanents {} -> Nothing
  CostComponent.ExilePermanents {} -> Nothing
  CostComponent.Unattach _ -> Nothing
  -- Nothing, and NOT Just Zone.Graveyard: rule 113.6m again, and these move
  -- OTHER cards.
  CostComponent.MoveCardsFromGraveyard {} -> Nothing
  CostComponent.ExileTopFromGraveyard _ -> Nothing
  CostComponent.PutExiledIntoGraveyard _ -> Nothing
  CostComponent.CollectEvidence {} -> Nothing
  CostComponent.ExileCardsTotalling _ -> Nothing
  CostComponent.CollectEvidenceOfTargets -> Nothing
  -- Nothing for the arms above's reason and one more: CR 702.167a's component
  -- moves objects out of TWO zones, so there is no single zone to name even if
  -- rule 113.6m asked about them.
  CostComponent.ExileMaterials {} -> Nothing
  CostComponent.DiscardCards {} -> Nothing
  -- Nothing, and NOT Just Zone.Hand as DiscardThis above answers, for the same
  -- reason the arms above give: CR 113.6m asks about an ability that moves THE
  -- OBJECT IT'S ON, and these move another card out of the payer's hand.
  CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
  CostComponent.MoveCardsFromHand {} -> Nothing
  -- Nothing for a further reason than the arms above: CR 701.20b moves no card
  -- at all, so there is no zone for CR 113.6m to be told about.
  CostComponent.RevealCardsFromHand _ -> Nothing
  -- Nothing, the arm above's reason: CR 701.4a moves no object at all, whichever
  -- of its two halves the payer takes, so there is no zone for CR 113.6m to be
  -- told about.
  CostComponent.Behold _ -> Nothing
  -- Nothing, and NOT Just Zone.Hand or Zone.Battlefield: CR 113.6m asks about an
  -- ability that moves THE OBJECT IT'S ON, and this exiles another object.
  CostComponent.BeholdAndExile _ -> Nothing
  -- Nothing, and NOT Just Zone.Library, for the arms above's reason: CR 701.17a
  -- and CR 406.2 move the cards on top of the paying player's library, which are
  -- OTHER cards than the object the cost is on -- a Millikin on the battlefield
  -- is not in the library it mills.
  CostComponent.MoveTopOfLibrary _ -> Nothing
  CostComponent.RevealTopOfLibrary _ -> Nothing
  CostComponent.DrawCard -> Nothing
  CostComponent.RevealSecretChoice -> Nothing
  CostComponent.PayPlayerCounters _ _ -> Nothing
  CostComponent.AddLoyaltyToThis _ -> Nothing
  CostComponent.RemoveLoyaltyFromThis _ -> Nothing
  -- CR 122.1's counter is a marker and not an object, so removing one moves
  -- nothing out of any zone and CR 113.6's battlefield default stands. A FENCE and not proven
  -- behaviour, as ReturnThis' answer above is: Barkhide Troll's ability functions
  -- on the battlefield under either answer, so nothing separates them.
  CostComponent.RemoveCountersFromThis _ -> Nothing
  -- Nothing for the arm above's reason and one more: the counters come off
  -- ANOTHER permanent, which CR 113.6m does not ask about either way.
  CostComponent.RemoveCounters {} -> Nothing
  -- CR 122.6 puts counters on a permanent already where it is, so nothing moves
  -- out of any zone.
  CostComponent.PutCountersOnThis _ -> Nothing
  CostComponent.PutCountersOnPayer _ -> Nothing
  CostComponent.Blight _ -> Nothing
  -- Nothing, and NOT Just Zone.Graveyard: rule 113.6m asks about an ability that
  -- moves THE OBJECT IT'S ON, and CR 701.61a moves OTHER cards -- the
  -- MoveCardsFromGraveyard arm above's answer, for its reason, and the Food half
  -- is Sacrifice's.
  CostComponent.Forage _ -> Nothing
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

-- CR 113.6 / 604.2 / 702.178b: does the "as long as" grant that gives an object
-- this ability function where the object is? A grant is a static ability, so in
-- `home` (CR 113.6's battlefield default, or CR 113.6p's command zone), and
-- also in any zone the granted ability states (Loxodon Surveyor's ruling). True
-- for an ability no grant gives. Parun.ActivateSpec's Villainous Ogre craft
-- cases prove the off-battlefield half, and data/scenarios/vanguard's Synthetic
-- Steward Avatar pair the command-zone one.
--
-- CR 702.178b is max speed's rule and parun reads every grant by it: a printed
-- "as long as" grant of an ability that states a zone would test the
-- difference. Scryfall `o:/as long as .*, (this|~) has "/ o:graveyard -o:"max
-- speed"`, 2026-10-15, finds none.
grantFunctionsIn :: Zone.Zone -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Zone.Zone -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
grantFunctionsIn home delayed zone ability = case ActivatedAbility.condition ability of
  Nothing -> True
  Just _ -> zone == home || functionsIn home delayed zone ability
