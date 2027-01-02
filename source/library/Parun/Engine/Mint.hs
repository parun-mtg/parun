{-# LANGUAGE Safe #-}

-- | Builders for the abilities the engine writes itself rather than reads off a
-- card: a keyword's, a designation's, the rulebook's own. Its only imports are
-- types, so Parun.Engine.Keyword and the modules beneath it can use it.
module Parun.Engine.Mint where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope

-- | One clause (CR 608.2e) of these effects in order (CR 608.2c), with this
-- optionality and nothing else: no "if you do", no "if", no "otherwise", no
-- "unless".
clause :: Optionality.Optionality -> Seq.Seq (Effect.Effect card ability) -> Clause.Clause card ability
clause optionality = Clause.MkClause Nothing Nothing Nothing optionality Nothing False

mandatory :: Seq.Seq (Effect.Effect card ability) -> Clause.Clause card ability
mandatory = clause Optionality.Mandatory

-- | A printed "if" scoped to one clause (CR 608.2c), asked as it resolves.
mandatoryIf :: Condition.Condition -> Seq.Seq (Effect.Effect card ability) -> Clause.Clause card ability
mandatoryIf condition = Clause.MkClause Nothing (Just condition) Nothing Optionality.Mandatory Nothing False

-- | CR 118.12: "unless", or "you may pay ... if you do", by the gate's branch.
mandatoryPaying :: PayGate.PayGate -> Seq.Seq (Effect.Effect card ability) -> Clause.Clause card ability
mandatoryPaying gate = Clause.MkClause Nothing Nothing Nothing Optionality.Mandatory (Just gate) False

-- | "You may" (CR 603.5).
youMay :: Seq.Seq (Effect.Effect card ability) -> Clause.Clause card ability
youMay = clause (Optionality.Optional (PlayerRef.Relative PlayerRelation.You) MayPass.AllSeatsFirst)

-- | An ability that is not modal (CR 700.2).
oneMode :: Seq.Seq (Effect.Effect card ability) -> Modal.Modal card ability
oneMode = oneModeTargeting Map.empty

oneModeTargeting :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Seq.Seq (Effect.Effect card ability) -> Modal.Modal card ability
oneModeTargeting slots = oneModeOf slots . Seq.singleton . mandatory

oneModeOf :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Seq.Seq (Clause.Clause card ability) -> Modal.Modal card ability
oneModeOf slots clauses = Modal.MkModal (Seq.singleton (Mode.MkMode clauses slots)) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory ModeListing.Bulleted Seq.empty

-- | A triggered ability (CR 603.1) of one `oneMode`, with no intervening "if"
-- (CR 603.4).
trigger :: TriggerCondition.TriggerCondition -> Seq.Seq (Effect.Effect card ability) -> TriggeredAbility.TriggeredAbility card ability
trigger condition = triggerOf condition Nothing . oneMode

triggerIf :: TriggerCondition.TriggerCondition -> Condition.Condition -> Seq.Seq (Effect.Effect card ability) -> TriggeredAbility.TriggeredAbility card ability
triggerIf condition intervening = triggerOf condition (Just intervening) . oneMode

triggerOf :: TriggerCondition.TriggerCondition -> Maybe Condition.Condition -> Modal.Modal card ability -> TriggeredAbility.TriggeredAbility card ability
triggerOf condition intervening modal =
  TriggeredAbility.MkTriggeredAbility
    { TriggeredAbility.condition = condition,
      TriggeredAbility.modal = modal,
      TriggeredAbility.intervening = intervening,
      TriggeredAbility.checked = InterveningCheck.OnTriggerAndResolution,
      TriggeredAbility.name = Nothing,
      TriggeredAbility.limit = TriggerLimit.Unlimited,
      TriggeredAbility.functionsFrom = Set.empty,
      TriggeredAbility.keyword = Nothing,
      TriggeredAbility.fixed = []
    }

-- | "At the beginning of your upkeep" (CR 503.1).
yourUpkeep :: TriggerCondition.TriggerCondition
yourUpkeep = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Beginning BeginningStep.Upkeep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))

-- | "Whenever ... casts a spell" (CR 601.2i), the filter naming whose and
-- which; never for a copy.
spellCast :: Filter.Filter Keyword.Keyword -> TriggerCondition.TriggerCondition
spellCast = TriggerCondition.SpellCast . SpellCast.matching

-- | "When you cast this spell" (CR 601.2i).
selfCast :: TriggerCondition.TriggerCondition
selfCast = TriggerCondition.SpellCast SpellCast.self

-- | "Whenever this creature deals combat damage to a player". A PLAYER and not
-- an opponent: rules 702.70a, 702.99a, 702.112a and 702.115a all word it so.
dealsCombatDamageToAPlayer :: TriggerCondition.TriggerCondition
dealsCombatDamageToAPlayer =
  TriggerCondition.DealsDamage
    DamageTrigger.MkDamageTrigger
      { DamageTrigger.actor = ActingPermanent.Self,
        DamageTrigger.kind = Just DamageKind.Combat,
        DamageTrigger.recipients = Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)),
        DamageTrigger.comparison = Comparison.AtLeast,
        DamageTrigger.amount = 0,
        DamageTrigger.perRecipient = False,
        DamageTrigger.frequency = TriggerFrequency.EveryTime,
        DamageTrigger.batching = Batching.EachOccurrence,
        DamageTrigger.fightOrBite = False,
        DamageTrigger.lethal = False
      }

-- | CR 305.6's intrinsic mana ability's cost: {T} and nothing else.
intrinsicManaCost :: Cost.Cost Keyword.Keyword
intrinsicManaCost =
  Cost.MkCost
    { Cost.mana = Just (ManaCost.MkManaCost []),
      Cost.components = [CostComponent.TapThis]
    }

intrinsicManaClause :: ManaType.ManaType -> Clause.Clause card ability
intrinsicManaClause manaType =
  Clause.MkClause
    { Clause.ifTaken = Nothing,
      Clause.condition = Nothing,
      Clause.orElse = Nothing,
      Clause.optionality = Optionality.Mandatory,
      Clause.payGate = Nothing,
      Clause.simultaneous = False,
      Clause.effects = Seq.singleton (Effect.AddMana (intrinsicManaAddition manaType))
    }

-- | CR 305.6: every field beyond the type takes the value an unwritten clause
-- means -- CR 109.5's "you", CR 106.4's ordinary loss as the step ends, and
-- neither of CR 106.6's two clauses.
intrinsicManaAddition :: ManaType.ManaType -> ManaAddition.ManaAddition
intrinsicManaAddition manaType =
  ManaAddition.MkManaAddition
    { ManaAddition.player = PlayerRef.Relative PlayerRelation.You,
      ManaAddition.production = ManaProduction.OfType manaType,
      ManaAddition.count = Quantity.Literal 1,
      ManaAddition.retention = ManaRetention.Ordinary,
      ManaAddition.restriction = Nothing,
      ManaAddition.rider = Nothing,
      ManaAddition.whenSpent = Nothing,
      ManaAddition.choosesColor = False
    }

-- | The ability `intrinsicManaCost` and `intrinsicManaClause` make, whole, for
-- an object that has it without being a land with a basic land type (Manascape
-- Refractor).
intrinsicManaAbility :: ManaType.ManaType -> ActivatedAbility.ActivatedAbility card ability
intrinsicManaAbility manaType =
  ActivatedAbility.MkActivatedAbility
    { ActivatedAbility.cost = intrinsicManaCost,
      ActivatedAbility.costChoices = [],
      ActivatedAbility.maximumX = [],
      ActivatedAbility.definedX = Nothing,
      ActivatedAbility.modal = oneModeOf Map.empty (Seq.singleton (intrinsicManaClause manaType)),
      ActivatedAbility.restrictions = [],
      ActivatedAbility.activator = Activator.Related PlayerRelation.You,
      ActivatedAbility.condition = Nothing,
      ActivatedAbility.name = Nothing,
      ActivatedAbility.keyword = Nothing,
      ActivatedAbility.copyability = Copyability.Copyable,
      ActivatedAbility.chosenPlayer = Nothing
    }
