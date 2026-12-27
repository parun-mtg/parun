{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with P to Q.
module Parun.CodecSpec.PToQ where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PaidExpirySpec
import qualified Parun.Codec.PairedActionSpec
import qualified Parun.Codec.PairingSpec
import qualified Parun.Codec.PairwiseFrameSpec
import qualified Parun.Codec.ParityOperandSpec
import qualified Parun.Codec.ParitySpec
import qualified Parun.Codec.PartnerTextSpec
import qualified Parun.Codec.PastActivationSpec
import qualified Parun.Codec.PastRollSpec
import qualified Parun.Codec.PastTurnSpec
import qualified Parun.Codec.PayBranchSpec
import qualified Parun.Codec.PayGateSpec
import qualified Parun.Codec.PayObligationSpec
import qualified Parun.Codec.PayToEnterBySpec
import qualified Parun.Codec.PayToEnterSpec
import qualified Parun.Codec.PayerGroupingSpec
import qualified Parun.Codec.PayingSpec
import qualified Parun.Codec.PaymentDecisionSpec
import qualified Parun.Codec.PendingEntryEffectSpec
import qualified Parun.Codec.PendingOriginSpec
import qualified Parun.Codec.PendingReplacementEffectSpec
import qualified Parun.Codec.PendingSkipEffectSpec
import qualified Parun.Codec.PendingTriggerSpec
import qualified Parun.Codec.PerTargetSpec
import qualified Parun.Codec.PermanentActionSpec
import qualified Parun.Codec.PermanentActsTriggerSpec
import qualified Parun.Codec.PermanentBecomesDesignatedSpec
import qualified Parun.Codec.PermanentCandidateSpec
import qualified Parun.Codec.PermanentIsDealtDamageSpec
import qualified Parun.Codec.PermanentWasSacrificedSpec
import qualified Parun.Codec.PermanentsDealDamageToPlayerSpec
import qualified Parun.Codec.PermissionCostSpec
import qualified Parun.Codec.PermissionLimitSpec
import qualified Parun.Codec.PermissionPoolSpec
import qualified Parun.Codec.PermissionVerbSpec
import qualified Parun.Codec.PhaseDirectionSpec
import qualified Parun.Codec.PhasePatternSpec
import qualified Parun.Codec.PhaseSelectorSpec
import qualified Parun.Codec.PhaseSpec
import qualified Parun.Codec.PhasedOutSpec
import qualified Parun.Codec.PickedActSpec
import qualified Parun.Codec.PileDrawSpec
import qualified Parun.Codec.PileSpec
import qualified Parun.Codec.PilingSpec
import qualified Parun.Codec.PlacementSpec
import qualified Parun.Codec.PlanarDieFaceSpec
import qualified Parun.Codec.PlanarDieRolledSpec
import qualified Parun.Codec.PlanarDieTriggerSpec
import qualified Parun.Codec.PlaneswalkAwaySpec
import qualified Parun.Codec.PlaneswalkCauseSpec
import qualified Parun.Codec.PlaneswalkRSpec
import qualified Parun.Codec.PlaneswalkRewriteSpec
import qualified Parun.Codec.PlaneswalkSpec
import qualified Parun.Codec.PlaneswalkedFromSpec
import qualified Parun.Codec.PlayAllowanceSpec
import qualified Parun.Codec.PlayAsCopySpec
import qualified Parun.Codec.PlayBudgetSpec
import qualified Parun.Codec.PlayPermissionOriginSpec
import qualified Parun.Codec.PlayerActionSpec
import qualified Parun.Codec.PlayerActsOnSpec
import qualified Parun.Codec.PlayerActsTriggerSpec
import qualified Parun.Codec.PlayerChoiceSpec
import qualified Parun.Codec.PlayerControlSpec
import qualified Parun.Codec.PlayerCounterKindSpec
import qualified Parun.Codec.PlayerCounterTallySpec
import qualified Parun.Codec.PlayerCountersAreSpec
import qualified Parun.Codec.PlayerCountersPartSpec
import qualified Parun.Codec.PlayerCountersPlacedSpec
import qualified Parun.Codec.PlayerCountersRemovedSpec
import qualified Parun.Codec.PlayerCountersSpec
import qualified Parun.Codec.PlayerDesignationSpec
import qualified Parun.Codec.PlayerDesignationTallySpec
import qualified Parun.Codec.PlayerDrawsNthCardSpec
import qualified Parun.Codec.PlayerEffectSpec
import qualified Parun.Codec.PlayerExpendsSpec
import qualified Parun.Codec.PlayerIdSpec
import qualified Parun.Codec.PlayerInstructionSpec
import qualified Parun.Codec.PlayerIsDealtDamageSpec
import qualified Parun.Codec.PlayerQuantitySpec
import qualified Parun.Codec.PlayerRefSpec
import qualified Parun.Codec.PlayerRelationSpec
import qualified Parun.Codec.PlayerSacrificesSpec
import qualified Parun.Codec.PlayerScopeSpec
import qualified Parun.Codec.PlayerSlotSpec
import qualified Parun.Codec.PlayerSpec
import qualified Parun.Codec.PlayerStaticAbilitySpec
import qualified Parun.Codec.PlayerViewSpec
import qualified Parun.Codec.PlayersWhoSpec
import qualified Parun.Codec.PlaysLandSpec
import qualified Parun.Codec.PlotFromZoneSpec
import qualified Parun.Codec.PlusSpec
import qualified Parun.Codec.PoolSpec
import qualified Parun.Codec.PowerSpec
import qualified Parun.Codec.PowerToughnessIsSpec
import qualified Parun.Codec.PregameExileSpec
import qualified Parun.Codec.PreventAllDamageSpec
import qualified Parun.Codec.PreventNextDamageSpec
import qualified Parun.Codec.PreventionRiderSpec
import qualified Parun.Codec.PreventionSpec
import qualified Parun.Codec.PrintedCardSpec
import qualified Parun.Codec.PrintedReplacementSpec
import qualified Parun.Codec.PrintedTextsSpec
import qualified Parun.Codec.PrintingIdSpec
import qualified Parun.Codec.PrintingSpec
import qualified Parun.Codec.PrintingTableSpec
import qualified Parun.Codec.ProducedTypeSpec
import qualified Parun.Codec.ProductionTagSpec
import qualified Parun.Codec.ProhibitSpec
import qualified Parun.Codec.ProhibitedCostSpec
import qualified Parun.Codec.ProhibitionSpec
import qualified Parun.Codec.ProjectedCharacteristicsSpec
import qualified Parun.Codec.ProtectionSpec
import qualified Parun.Codec.PrototypeSpec
import qualified Parun.Codec.PutCounterOfEachKindSpec
import qualified Parun.Codec.PutCountersFromSpec
import qualified Parun.Codec.PutCountersPartSpec
import qualified Parun.Codec.PutCountersSpec
import qualified Parun.Codec.PutIntoZoneTriggerSpec
import qualified Parun.Codec.PuzzleSpec
import qualified Parun.Codec.QualityChooserSpec
import qualified Parun.Codec.QuantitySpec
import qualified Parun.Codec.QuestionSpec
import qualified Parun.Codec.QuotientSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.PutIntoZoneTriggerSpec.spec s
  Parun.Codec.PuzzleSpec.spec s
  Parun.Codec.PregameExileSpec.spec s
  Parun.Codec.PrintingTableSpec.spec s
  Parun.Codec.QuotientSpec.spec s
  Parun.Codec.PlayerInstructionSpec.spec s
  Parun.Codec.PlayerViewSpec.spec s
  Parun.Codec.QuestionSpec.spec s
  Parun.Codec.ParityOperandSpec.spec s
  Parun.Codec.ParitySpec.spec s
  Parun.Codec.PaidExpirySpec.spec s
  Parun.Codec.PairedActionSpec.spec s
  Parun.Codec.PairingSpec.spec s
  Parun.Codec.PairwiseFrameSpec.spec s
  Parun.Codec.PartnerTextSpec.spec s
  Parun.Codec.PastActivationSpec.spec s
  Parun.Codec.PastRollSpec.spec s
  Parun.Codec.PayBranchSpec.spec s
  Parun.Codec.PayGateSpec.spec s
  Parun.Codec.PerTargetSpec.spec s
  Parun.Codec.PastTurnSpec.spec s
  Parun.Codec.PayingSpec.spec s
  Parun.Codec.PaymentDecisionSpec.spec s
  Parun.Codec.PayObligationSpec.spec s
  Parun.Codec.PayToEnterSpec.spec s
  Parun.Codec.PayToEnterBySpec.spec s
  Parun.Codec.PayerGroupingSpec.spec s
  Parun.Codec.PendingEntryEffectSpec.spec s
  Parun.Codec.PendingOriginSpec.spec s
  Parun.Codec.PendingReplacementEffectSpec.spec s
  Parun.Codec.PendingSkipEffectSpec.spec s
  Parun.Codec.PendingTriggerSpec.spec s
  Parun.Codec.PermanentActionSpec.spec s
  Parun.Codec.PermanentActsTriggerSpec.spec s
  Parun.Codec.PermanentBecomesDesignatedSpec.spec s
  Parun.Codec.PermanentCandidateSpec.spec s
  Parun.Codec.PlayerActsOnSpec.spec s
  Parun.Codec.PermanentsDealDamageToPlayerSpec.spec s
  Parun.Codec.PermanentWasSacrificedSpec.spec s
  Parun.Codec.PermissionCostSpec.spec s
  Parun.Codec.PermissionLimitSpec.spec s
  Parun.Codec.PermissionPoolSpec.spec s
  Parun.Codec.PermissionVerbSpec.spec s
  Parun.Codec.PhasedOutSpec.spec s
  Parun.Codec.PhaseDirectionSpec.spec s
  Parun.Codec.PhasePatternSpec.spec s
  Parun.Codec.PhaseSelectorSpec.spec s
  Parun.Codec.PhaseSpec.spec s
  Parun.Codec.PickedActSpec.spec s
  Parun.Codec.PileDrawSpec.spec s
  Parun.Codec.PileSpec.spec s
  Parun.Codec.PilingSpec.spec s
  Parun.Codec.PlacementSpec.spec s
  Parun.Codec.PlanarDieFaceSpec.spec s
  Parun.Codec.PlanarDieTriggerSpec.spec s
  Parun.Codec.PlanarDieRolledSpec.spec s
  Parun.Codec.PlaneswalkedFromSpec.spec s
  Parun.Codec.PlayAsCopySpec.spec s
  Parun.Codec.PlayerActionSpec.spec s
  Parun.Codec.PlayerActsTriggerSpec.spec s
  Parun.Codec.PlayerChoiceSpec.spec s
  Parun.Codec.PlayerControlSpec.spec s
  Parun.Codec.PlayerCounterKindSpec.spec s
  Parun.Codec.PlayerCountersAreSpec.spec s
  Parun.Codec.PlayerCountersPlacedSpec.spec s
  Parun.Codec.PlayerCountersRemovedSpec.spec s
  Parun.Codec.PlayerCountersPartSpec.spec s
  Parun.Codec.PlayerCountersSpec.spec s
  Parun.Codec.PlayerCounterTallySpec.spec s
  Parun.Codec.PermanentIsDealtDamageSpec.spec s
  Parun.Codec.PlayerIsDealtDamageSpec.spec s
  Parun.Codec.PlayersWhoSpec.spec s
  Parun.Codec.PlayerDesignationSpec.spec s
  Parun.Codec.PlayerDesignationTallySpec.spec s
  Parun.Codec.PlayerDrawsNthCardSpec.spec s
  Parun.Codec.PlayerExpendsSpec.spec s
  Parun.Codec.PlayerEffectSpec.spec s
  Parun.Codec.PlayerIdSpec.spec s
  Parun.Codec.PlayerQuantitySpec.spec s
  Parun.Codec.PlayerRefSpec.spec s
  Parun.Codec.PlayerRelationSpec.spec s
  Parun.Codec.PlayerSacrificesSpec.spec s
  Parun.Codec.PlayerScopeSpec.spec s
  Parun.Codec.PlayerSpec.spec s
  Parun.Codec.PlayerStaticAbilitySpec.spec s
  Parun.Codec.PlayAllowanceSpec.spec s
  Parun.Codec.PlayBudgetSpec.spec s
  Parun.Codec.PlayPermissionOriginSpec.spec s
  Parun.Codec.PlaysLandSpec.spec s
  Parun.Codec.PlotFromZoneSpec.spec s
  Parun.Codec.PlusSpec.spec s
  Parun.Codec.PoolSpec.spec s
  Parun.Codec.PowerSpec.spec s
  Parun.Codec.PowerToughnessIsSpec.spec s
  Parun.Codec.PreventAllDamageSpec.spec s
  Parun.Codec.PreventionRiderSpec.spec s
  Parun.Codec.PreventionSpec.spec s
  Parun.Codec.PreventNextDamageSpec.spec s
  Parun.Codec.PrintedCardSpec.spec s
  Parun.Codec.PrintedReplacementSpec.spec s
  Parun.Codec.PrintedTextsSpec.spec s
  Parun.Codec.PrintingIdSpec.spec s
  Parun.Codec.PrintingSpec.spec s
  Parun.Codec.ProducedTypeSpec.spec s
  Parun.Codec.ProductionTagSpec.spec s
  Parun.Codec.ProhibitedCostSpec.spec s
  Parun.Codec.ProhibitionSpec.spec s
  Parun.Codec.ProhibitSpec.spec s
  Parun.Codec.ProjectedCharacteristicsSpec.spec s
  Parun.Codec.ProtectionSpec.spec s
  Parun.Codec.PrototypeSpec.spec s
  Parun.Codec.PutCountersFromSpec.spec s
  Parun.Codec.PutCounterOfEachKindSpec.spec s
  Parun.Codec.PutCountersPartSpec.spec s
  Parun.Codec.PutCountersSpec.spec s
  Parun.Codec.QuantitySpec.spec s
  Parun.Codec.PlaneswalkAwaySpec.spec s
  Parun.Codec.PlaneswalkCauseSpec.spec s
  Parun.Codec.PlaneswalkRSpec.spec s
  Parun.Codec.PlaneswalkRewriteSpec.spec s
  Parun.Codec.PlaneswalkSpec.spec s
  Parun.Codec.PlayerSlotSpec.spec s
  Parun.Codec.QualityChooserSpec.spec s
