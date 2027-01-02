{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with R to S.
module Parun.CodecSpec.RToS where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RangeOfInfluenceSpec
import qualified Parun.Codec.ReachSpec
import qualified Parun.Codec.ReadinessSpec
import qualified Parun.Codec.RecipientRefSpec
import qualified Parun.Codec.RecipientSpec
import qualified Parun.Codec.RedirectDamageSpec
import qualified Parun.Codec.RedirectDestinationSpec
import qualified Parun.Codec.ReferenceSpec
import qualified Parun.Codec.RegenerabilitySpec
import qualified Parun.Codec.ReinforceSpec
import qualified Parun.Codec.RemovalIsSpec
import qualified Parun.Codec.RemovalSpec
import qualified Parun.Codec.RemoveCommanderDamageSpec
import qualified Parun.Codec.RemoveCountersSpec
import qualified Parun.Codec.RemoveFromCombatSpec
import qualified Parun.Codec.RemoveFromGameSpec
import qualified Parun.Codec.RemovePlayerCountersSpec
import qualified Parun.Codec.RepeatIfSpec
import qualified Parun.Codec.RepeatSpec
import qualified Parun.Codec.ReplaceSpec
import qualified Parun.Codec.ReplacedEventSpec
import qualified Parun.Codec.ReplacementEffectSpec
import qualified Parun.Codec.ReplacementOriginSpec
import qualified Parun.Codec.ReplacementProvenanceSpec
import qualified Parun.Codec.RequestSpec
import qualified Parun.Codec.RequireAttackSpec
import qualified Parun.Codec.RequireBlockSpec
import qualified Parun.Codec.RequiredBlockersSpec
import qualified Parun.Codec.RequiredDefenderSpec
import qualified Parun.Codec.RequirementAritySpec
import qualified Parun.Codec.RerollReachSpec
import qualified Parun.Codec.ReselectAttackSpec
import qualified Parun.Codec.ReselectedAttackSpec
import qualified Parun.Codec.ResolvingSpec
import qualified Parun.Codec.RestrictedActionSpec
import qualified Parun.Codec.RestrictedCreaturesSpec
import qualified Parun.Codec.ResultSpec
import qualified Parun.Codec.RetainedCharacteristicSpec
import qualified Parun.Codec.ReturnPermanentsSpec
import qualified Parun.Codec.RevealAnyNumberSpec
import qualified Parun.Codec.RevealCauseSpec
import qualified Parun.Codec.RevealObligationSpec
import qualified Parun.Codec.RevealSpec
import qualified Parun.Codec.RevealTimingSpec
import qualified Parun.Codec.RevealedSpec
import qualified Parun.Codec.RevealedThisWaySpec
import qualified Parun.Codec.RiderClauseSpec
import qualified Parun.Codec.RiderObligationSpec
import qualified Parun.Codec.RollAdjustmentSpec
import qualified Parun.Codec.RollCauseSpec
import qualified Parun.Codec.RollDieSpec
import qualified Parun.Codec.RollEndSpec
import qualified Parun.Codec.RollExtremeSpec
import qualified Parun.Codec.RollKindSpec
import qualified Parun.Codec.RollModifierSpec
import qualified Parun.Codec.RollReadingSpec
import qualified Parun.Codec.RollShiftSpec
import qualified Parun.Codec.RollTotalsThisTurnSpec
import qualified Parun.Codec.RollTriggerSpec
import qualified Parun.Codec.RolledNumberSpec
import qualified Parun.Codec.RoomHalfSpec
import qualified Parun.Codec.RoomIndexSpec
import qualified Parun.Codec.RoundingSpec
import qualified Parun.Codec.RuleAbilitiesSpec
import qualified Parun.Codec.RuleChangeSpec
import qualified Parun.Codec.RuleFamilySpec
import qualified Parun.Codec.RulePermissionSpec
import qualified Parun.Codec.RuleWaiverSpec
import qualified Parun.Codec.SacrificeCauseSpec
import qualified Parun.Codec.SacrificeEffectSpec
import qualified Parun.Codec.SacrificeSpec
import qualified Parun.Codec.SacrificeTriggerSpec
import qualified Parun.Codec.SacrificerSpec
import qualified Parun.Codec.ScalingSpec
import qualified Parun.Codec.ScenarioSpec
import qualified Parun.Codec.SchemaSpec
import qualified Parun.Codec.ScopeSpec
import qualified Parun.Codec.SearchBudgetSpec
import qualified Parun.Codec.SearchDestinationSpec
import qualified Parun.Codec.SearchMethodSpec
import qualified Parun.Codec.SearchPortionSpec
import qualified Parun.Codec.SearchSpec
import qualified Parun.Codec.SeatSideSpec
import qualified Parun.Codec.SeatSpec
import qualified Parun.Codec.SeatViewSpec
import qualified Parun.Codec.SecretNamesSpec
import qualified Parun.Codec.SetBasePowerToughnessSpec
import qualified Parun.Codec.SetClassLevelSpec
import qualified Parun.Codec.SetHalfLockedSpec
import qualified Parun.Codec.SetPowerToughnessSpec
import qualified Parun.Codec.ShownCardsSpec
import qualified Parun.Codec.ShownDieSpec
import qualified Parun.Codec.ShowsSpec
import qualified Parun.Codec.ShuffleIntoLibrarySpec
import qualified Parun.Codec.SideDeckSpec
import qualified Parun.Codec.SightSpec
import qualified Parun.Codec.SittingSpec
import qualified Parun.Codec.SkipPhaseSpec
import qualified Parun.Codec.SkipWindowSpec
import qualified Parun.Codec.SlotChooserSpec
import qualified Parun.Codec.SlotCountSpec
import qualified Parun.Codec.SlotNameSpec
import qualified Parun.Codec.SlotStepSpec
import qualified Parun.Codec.SoleDesignationSpec
import qualified Parun.Codec.SourceAbilitiesSpec
import qualified Parun.Codec.SourceChoicesSpec
import qualified Parun.Codec.SourceDealtDamageSpec
import qualified Parun.Codec.SourcePlayerSpec
import qualified Parun.Codec.SpecialActionSpec
import qualified Parun.Codec.SpecializeConditionSpec
import qualified Parun.Codec.SpecializeIntoSpec
import qualified Parun.Codec.SpecializeSpec
import qualified Parun.Codec.SpeedDecreaseSpec
import qualified Parun.Codec.SpellCastSpec
import qualified Parun.Codec.SpellTallySpec
import qualified Parun.Codec.SpellWasCastSpec
import qualified Parun.Codec.SpellWasCopiedSpec
import qualified Parun.Codec.SpendManaAsThoughSpec
import qualified Parun.Codec.SpendScopeSpec
import qualified Parun.Codec.SpendTriggerSpec
import qualified Parun.Codec.SpentOnSpec
import qualified Parun.Codec.SpliceSpec
import qualified Parun.Codec.SquareRootSpec
import qualified Parun.Codec.StackObjectKindSpec
import qualified Parun.Codec.StackPlacementSpec
import qualified Parun.Codec.StackedAbilitySpec
import qualified Parun.Codec.StartingHandSizeSpec
import qualified Parun.Codec.StartingLifeChangeSpec
import qualified Parun.Codec.StateBasedActionSpec
import qualified Parun.Codec.StatedFlipSpec
import qualified Parun.Codec.StaticAbilitySpec
import qualified Parun.Codec.StatusSpec
import qualified Parun.Codec.StepBeganSpec
import qualified Parun.Codec.StepBeginsSpec
import qualified Parun.Codec.StepEdgeSpec
import qualified Parun.Codec.StepOccurrenceSpec
import qualified Parun.Codec.StepOfSeatsSpec
import qualified Parun.Codec.StickerKindSpec
import qualified Parun.Codec.StickerSheetSpec
import qualified Parun.Codec.StoredResultSpec
import qualified Parun.Codec.SubtypeChoiceSpec
import qualified Parun.Codec.SubtypeFamilySpec
import qualified Parun.Codec.SubtypeSpec
import qualified Parun.Codec.SubtypesAreSpec
import qualified Parun.Codec.SuperlativeSpec
import qualified Parun.Codec.SupertypeSpec
import qualified Parun.Codec.SuspendCountersSpec
import qualified Parun.Codec.SuspendSpec
import qualified Parun.Codec.SwapSourceSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.ReplacedEventSpec.spec s
  Parun.Codec.RuleChangeSpec.spec s
  Parun.Codec.RulePermissionSpec.spec s
  Parun.Codec.RuleWaiverSpec.spec s
  Parun.Codec.RollKindSpec.spec s
  Parun.Codec.RollCauseSpec.spec s
  Parun.Codec.RollReadingSpec.spec s
  Parun.Codec.RollTriggerSpec.spec s
  Parun.Codec.RolledNumberSpec.spec s
  Parun.Codec.RuleFamilySpec.spec s
  Parun.Codec.SacrificeTriggerSpec.spec s
  Parun.Codec.SacrificeCauseSpec.spec s
  Parun.Codec.SearchBudgetSpec.spec s
  Parun.Codec.SearchMethodSpec.spec s
  Parun.Codec.SeatSideSpec.spec s
  Parun.Codec.SeatViewSpec.spec s
  Parun.Codec.RequestSpec.spec s
  Parun.Codec.SecretNamesSpec.spec s
  Parun.Codec.SittingSpec.spec s
  Parun.Codec.SpellTallySpec.spec s
  Parun.Codec.SubtypeChoiceSpec.spec s
  Parun.Codec.SuperlativeSpec.spec s
  Parun.Codec.RangeOfInfluenceSpec.spec s
  Parun.Codec.ReachSpec.spec s
  Parun.Codec.ReadinessSpec.spec s
  Parun.Codec.RecipientSpec.spec s
  Parun.Codec.RecipientRefSpec.spec s
  Parun.Codec.RedirectDamageSpec.spec s
  Parun.Codec.RedirectDestinationSpec.spec s
  Parun.Codec.ReferenceSpec.spec s
  Parun.Codec.RegenerabilitySpec.spec s
  Parun.Codec.ReinforceSpec.spec s
  Parun.Codec.RemovalSpec.spec s
  Parun.Codec.RemovalIsSpec.spec s
  Parun.Codec.RemoveCommanderDamageSpec.spec s
  Parun.Codec.RemoveCountersSpec.spec s
  Parun.Codec.RemoveFromGameSpec.spec s
  Parun.Codec.ReselectAttackSpec.spec s
  Parun.Codec.ReselectedAttackSpec.spec s
  Parun.Codec.RemoveFromCombatSpec.spec s
  Parun.Codec.RemovePlayerCountersSpec.spec s
  Parun.Codec.RepeatIfSpec.spec s
  Parun.Codec.RepeatSpec.spec s
  Parun.Codec.ReplacementEffectSpec.spec s
  Parun.Codec.ReplacementOriginSpec.spec s
  Parun.Codec.ReplacementProvenanceSpec.spec s
  Parun.Codec.ReplaceSpec.spec s
  Parun.Codec.RequireAttackSpec.spec s
  Parun.Codec.RequireBlockSpec.spec s
  Parun.Codec.RequiredDefenderSpec.spec s
  Parun.Codec.RequirementAritySpec.spec s
  Parun.Codec.RequiredBlockersSpec.spec s
  Parun.Codec.ResolvingSpec.spec s
  Parun.Codec.RestrictedCreaturesSpec.spec s
  Parun.Codec.ResultSpec.spec s
  Parun.Codec.RetainedCharacteristicSpec.spec s
  Parun.Codec.ReturnPermanentsSpec.spec s
  Parun.Codec.RevealAnyNumberSpec.spec s
  Parun.Codec.RevealCauseSpec.spec s
  Parun.Codec.RevealTimingSpec.spec s
  Parun.Codec.RevealedThisWaySpec.spec s
  Parun.Codec.RevealObligationSpec.spec s
  Parun.Codec.RiderObligationSpec.spec s
  Parun.Codec.RevealedSpec.spec s
  Parun.Codec.RevealSpec.spec s
  Parun.Codec.RollDieSpec.spec s
  Parun.Codec.RollTotalsThisTurnSpec.spec s
  Parun.Codec.RerollReachSpec.spec s
  Parun.Codec.RollAdjustmentSpec.spec s
  Parun.Codec.RollEndSpec.spec s
  Parun.Codec.RollExtremeSpec.spec s
  Parun.Codec.RollModifierSpec.spec s
  Parun.Codec.RollShiftSpec.spec s
  Parun.Codec.RoomHalfSpec.spec s
  Parun.Codec.RoomIndexSpec.spec s
  Parun.Codec.RiderClauseSpec.spec s
  Parun.Codec.RoundingSpec.spec s
  Parun.Codec.RuleAbilitiesSpec.spec s
  Parun.Codec.SacrificeEffectSpec.spec s
  Parun.Codec.SacrificerSpec.spec s
  Parun.Codec.SacrificeSpec.spec s
  Parun.Codec.ScalingSpec.spec s
  Parun.Codec.ScenarioSpec.spec s
  Parun.Codec.SchemaSpec.spec s
  Parun.Codec.ScopeSpec.spec s
  Parun.Codec.SearchDestinationSpec.spec s
  Parun.Codec.SearchPortionSpec.spec s
  Parun.Codec.SearchSpec.spec s
  Parun.Codec.SeatSpec.spec s
  Parun.Codec.SetBasePowerToughnessSpec.spec s
  Parun.Codec.SetClassLevelSpec.spec s
  Parun.Codec.SetHalfLockedSpec.spec s
  Parun.Codec.SetPowerToughnessSpec.spec s
  Parun.Codec.ShownCardsSpec.spec s
  Parun.Codec.SightSpec.spec s
  Parun.Codec.ShownDieSpec.spec s
  Parun.Codec.ShowsSpec.spec s
  Parun.Codec.ShuffleIntoLibrarySpec.spec s
  Parun.Codec.SideDeckSpec.spec s
  Parun.Codec.SkipPhaseSpec.spec s
  Parun.Codec.SkipWindowSpec.spec s
  Parun.Codec.SlotChooserSpec.spec s
  Parun.Codec.SlotCountSpec.spec s
  Parun.Codec.SlotNameSpec.spec s
  Parun.Codec.SlotStepSpec.spec s
  Parun.Codec.SoleDesignationSpec.spec s
  Parun.Codec.SourceAbilitiesSpec.spec s
  Parun.Codec.SourceChoicesSpec.spec s
  Parun.Codec.SourceDealtDamageSpec.spec s
  Parun.Codec.SourcePlayerSpec.spec s
  Parun.Codec.SpecialActionSpec.spec s
  Parun.Codec.SpecializeConditionSpec.spec s
  Parun.Codec.SpecializeIntoSpec.spec s
  Parun.Codec.SpecializeSpec.spec s
  Parun.Codec.SpeedDecreaseSpec.spec s
  Parun.Codec.SpellCastSpec.spec s
  Parun.Codec.SpellWasCastSpec.spec s
  Parun.Codec.SpellWasCopiedSpec.spec s
  Parun.Codec.SpendManaAsThoughSpec.spec s
  Parun.Codec.SpendScopeSpec.spec s
  Parun.Codec.SpendTriggerSpec.spec s
  Parun.Codec.SpliceSpec.spec s
  Parun.Codec.SquareRootSpec.spec s
  Parun.Codec.StackObjectKindSpec.spec s
  Parun.Codec.StackPlacementSpec.spec s
  Parun.Codec.StackedAbilitySpec.spec s
  Parun.Codec.StartingHandSizeSpec.spec s
  Parun.Codec.StartingLifeChangeSpec.spec s
  Parun.Codec.StateBasedActionSpec.spec s
  Parun.Codec.StatedFlipSpec.spec s
  Parun.Codec.StaticAbilitySpec.spec s
  Parun.Codec.StatusSpec.spec s
  Parun.Codec.StepBeganSpec.spec s
  Parun.Codec.StepBeginsSpec.spec s
  Parun.Codec.StepEdgeSpec.spec s
  Parun.Codec.StepOccurrenceSpec.spec s
  Parun.Codec.StepOfSeatsSpec.spec s
  Parun.Codec.StickerKindSpec.spec s
  Parun.Codec.StickerSheetSpec.spec s
  Parun.Codec.StoredResultSpec.spec s
  Parun.Codec.SubtypeFamilySpec.spec s
  Parun.Codec.SubtypesAreSpec.spec s
  Parun.Codec.SubtypeSpec.spec s
  Parun.Codec.SupertypeSpec.spec s
  Parun.Codec.SuspendCountersSpec.spec s
  Parun.Codec.SuspendSpec.spec s
  Parun.Codec.SwapSourceSpec.spec s
  Parun.Codec.SpentOnSpec.spec s
  Parun.Codec.RestrictedActionSpec.spec s
