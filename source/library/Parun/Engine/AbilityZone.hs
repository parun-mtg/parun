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

-- CR 113.6m. Nothing for an ability that names no zone, which leaves CR 113.6's
-- own default. This is the ACTIVATED reading; Parun.Engine.Event.Trigger's
-- zonesFunctionedIn is the triggered one.
--
-- costZones below reads the cost's half and Parun.Engine.EffectZone the
-- effect's, over every mode (CR 700.2), and every answer is conjoined: an
-- ability whose cost and effect name different zones functions in neither
-- (data/scenarios/activate/cr-113-6m-an-ability-whose-cost-and-effect-name-different-zones-functions-in-nei.json).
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

-- CR 113.6m, asked of one zone. For an ability that names no zone at all, only
-- `home`: the battlefield, CR 113.6's default, or the command zone for an object
-- CR 113.6p names (Parun.Engine.Vanguard.homeZoneOf).
functionsIn :: Zone.Zone -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Zone.Zone -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
functionsIn home delayed zone ability = case zonesFunctionedIn delayed ability of
  Nothing -> zone == home
  Just named -> Set.member zone named

-- CR 113.6b: the zones a restriction says its ability's own object must be in
-- ("Activate only ... if this card is exiled"). Nothing for one stating none.
restrictionZones :: ActivationRestriction.ActivationRestriction -> Maybe (Set.Set Zone.Zone)
restrictionZones restriction = case restriction of
  ActivationRestriction.OnlyIf condition -> conditionZones condition
  _ -> Nothing

-- Only the bare "this object is there" count states a zone: "only if this
-- creature is attacking" asks a further fact of a permanent, and states none
-- beyond CR 113.6's default. An `Any` states every zone its members do, and none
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
-- none.
--
-- The rule is about an ability that moves THE OBJECT IT'S ON, so a component
-- that moves OTHER objects, or none, must answer Nothing and NOT the zone they
-- leave. One that takes the object off the BATTLEFIELD (SacrificeThis) answers
-- Nothing too, CR 113.6 already having it there. A fence for ReturnThis and
-- RemoveCountersFromThis, no test telling the two answers apart.
costZones :: Cost.Cost Keyword.Type.Keyword -> Set.Set Zone.Zone
costZones cost = foldMap (foldMap Set.singleton . zoneOfComponent) (Cost.components cost)

zoneOfComponent :: CostComponent.CostComponent Keyword.Type.Keyword -> Maybe Zone.Zone
zoneOfComponent component = case component of
  -- CR 702.29a: the hand, where cycling functions. LOAD-BEARING: the projection
  -- holds the minted cycling and reinforce abilities for every zone (CR 702.29b,
  -- 702.77b), and this keeps a permanent from offering them.
  CostComponent.DiscardThis _ -> Just Zone.Hand
  -- CR 113.6j rather than 113.6m: the reveal moves nothing, but it cannot be paid
  -- while the card is on the battlefield, so the ability functions in the hand.
  CostComponent.RevealThis -> Just Zone.Hand
  CostComponent.MoveThisFrom move -> case MoveThisFrom.zone move of
    Zone.Battlefield -> Nothing
    zone -> Just zone
  CostComponent.TapThis -> Nothing
  CostComponent.UntapThis -> Nothing
  CostComponent.ExertThis -> Nothing
  CostComponent.ReturnThis -> Nothing
  CostComponent.SacrificeThis -> Nothing
  CostComponent.PayLife _ -> Nothing
  CostComponent.PayComputedLife _ -> Nothing
  CostComponent.Sacrifice {} -> Nothing
  CostComponent.TapForTotalPower {} -> Nothing
  CostComponent.TapPermanents {} -> Nothing
  CostComponent.ReturnPermanents {} -> Nothing
  CostComponent.ExilePermanents {} -> Nothing
  CostComponent.Unattach _ -> Nothing
  CostComponent.MoveCardsFromGraveyard {} -> Nothing
  CostComponent.ExileTopFromGraveyard _ -> Nothing
  CostComponent.PutExiledIntoGraveyard _ -> Nothing
  CostComponent.CollectEvidence {} -> Nothing
  CostComponent.ExileCardsTotalling _ -> Nothing
  CostComponent.CollectEvidenceOfTargets -> Nothing
  CostComponent.ExileMaterials {} -> Nothing
  CostComponent.DiscardCards {} -> Nothing
  CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
  CostComponent.MoveCardsFromHand {} -> Nothing
  CostComponent.RevealCardsFromHand _ -> Nothing
  CostComponent.Behold _ -> Nothing
  CostComponent.BeholdAndExile _ -> Nothing
  CostComponent.MoveTopOfLibrary _ -> Nothing
  CostComponent.RevealTopOfLibrary _ -> Nothing
  CostComponent.DrawCard -> Nothing
  CostComponent.RevealSecretChoice -> Nothing
  CostComponent.UnstoreResult _ -> Nothing
  CostComponent.GiveUpLandPlay -> Nothing
  CostComponent.GiveFromOutsideTheGame _ -> Nothing
  CostComponent.FromOutsideTheGame _ -> Nothing
  CostComponent.PayPlayerCounters _ _ -> Nothing
  CostComponent.AddLoyaltyToThis _ -> Nothing
  CostComponent.RemoveLoyaltyFromThis _ -> Nothing
  CostComponent.RemoveCountersFromThis _ -> Nothing
  CostComponent.RemoveCounters {} -> Nothing
  CostComponent.PutCountersOnThis _ -> Nothing
  CostComponent.PutCountersOnPayer _ -> Nothing
  CostComponent.Blight _ -> Nothing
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
  CostComponent.InsteadOfMana _ -> Nothing
  CostComponent.VariableAtLeast _ -> Nothing
  CostComponent.VariableIs _ -> Nothing
  CostComponent.OneInstruction _ -> Nothing
  CostComponent.PayManaCostOf _ -> Nothing

-- CR 113.6 / 604.2 / 702.178b: does the "as long as" grant that gives an object
-- this ability function where the object is? A grant is a static ability, so in
-- `home` (CR 113.6's battlefield default, or CR 113.6p's command zone;
-- data/scenarios/vanguard/cr-113-6p-a-vanguard-s-as-long-as-activated-ability-is-in-its-view-in-the-command-zone.json),
-- and also in any zone the granted ability states (Loxodon Surveyor's ruling).
-- True for an ability no grant gives (Parun.ActivateSpec's "CR 118.3 / 702.167b
-- a Villainous Ogre card in the graveyard is no material with activated
-- abilities" proves the off-battlefield half).
--
-- CR 702.178b is max speed's rule and parun reads every grant by it: a printed
-- "as long as" grant of an ability that states a zone would test the
-- difference. Scryfall `o:/as long as .*, (this|~) has "/ o:graveyard -o:"max
-- speed"`, 2026-10-15, finds none.
grantFunctionsIn :: Zone.Zone -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Zone.Zone -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
grantFunctionsIn home delayed zone ability = case ActivatedAbility.condition ability of
  Nothing -> True
  Just _ -> zone == home || functionsIn home delayed zone ability
