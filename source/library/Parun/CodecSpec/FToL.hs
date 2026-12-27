{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with F to L.
module Parun.CodecSpec.FToL where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostDestinationSpec
import qualified Parun.Codec.FaceDownCharacteristicsSpec
import qualified Parun.Codec.FaceDownReasonSpec
import qualified Parun.Codec.FaceDownStateSpec
import qualified Parun.Codec.FaceSpec
import qualified Parun.Codec.FacingSpec
import qualified Parun.Codec.FightSpec
import qualified Parun.Codec.FilterPerspectiveSpec
import qualified Parun.Codec.FilterSpec
import qualified Parun.Codec.FlashPermissionSpec
import qualified Parun.Codec.FlipCoinSpec
import qualified Parun.Codec.FlipCountSpec
import qualified Parun.Codec.FlipOutcomeSpec
import qualified Parun.Codec.FlipStopSpec
import qualified Parun.Codec.FloatingCandidateSpec
import qualified Parun.Codec.ForEachNumberSpec
import qualified Parun.Codec.ForEachSpec
import qualified Parun.Codec.ForbidAttackSpec
import qualified Parun.Codec.ForbidBeingBlockedSpec
import qualified Parun.Codec.ForbiddenActSpec
import qualified Parun.Codec.ForbiddenCausingSpec
import qualified Parun.Codec.ForbiddenPaymentSpec
import qualified Parun.Codec.FormatSpec
import qualified Parun.Codec.FreeCastSpec
import qualified Parun.Codec.FromAnywhereSpec
import qualified Parun.Codec.FromOutsideTheGameSpec
import qualified Parun.Codec.FromReferenceSpec
import qualified Parun.Codec.GainControlSpec
import qualified Parun.Codec.GameEventSpec
import qualified Parun.Codec.GameExitSpec
import qualified Parun.Codec.GameLossRSpec
import qualified Parun.Codec.GameOutcomeSpec
import qualified Parun.Codec.GameSettingsSpec
import qualified Parun.Codec.GateXSpec
import qualified Parun.Codec.GiftSpec
import qualified Parun.Codec.GoalSpec
import qualified Parun.Codec.GrantCopyCastSpec
import qualified Parun.Codec.GrantLookAtExiledSpec
import qualified Parun.Codec.GrantPlayFromExileSpec
import qualified Parun.Codec.GrantZoneSpec
import qualified Parun.Codec.GrantedAbilitySpec
import qualified Parun.Codec.GraveyardOrderSpec
import qualified Parun.Codec.GroupQuantifierSpec
import qualified Parun.Codec.GuessAnswerSpec
import qualified Parun.Codec.GuessOverSpec
import qualified Parun.Codec.GuessSpec
import qualified Parun.Codec.GuessSubjectSpec
import qualified Parun.Codec.HalfUnlockedSpec
import qualified Parun.Codec.HandActionSpec
import qualified Parun.Codec.HandSightSpec
import qualified Parun.Codec.HandedChoiceSpec
import qualified Parun.Codec.HappeningSpec
import qualified Parun.Codec.HeldBoardSpec
import qualified Parun.Codec.HexproofExemptionSpec
import qualified Parun.Codec.HiddenZoneSpec
import qualified Parun.Codec.HolderSpec
import qualified Parun.Codec.HoldsBoundSpec
import qualified Parun.Codec.HopSpec
import qualified Parun.Codec.HostOfBoundSpec
import qualified Parun.Codec.HybridSpec
import qualified Parun.Codec.IfTakenSpec
import qualified Parun.Codec.IgnoredAbilitySpec
import qualified Parun.Codec.IgnoredRollSpec
import qualified Parun.Codec.IllegalTargetSpec
import qualified Parun.Codec.ImpendingSpec
import qualified Parun.Codec.InZoneSpec
import qualified Parun.Codec.InherentTriggerSourceSpec
import qualified Parun.Codec.InitiativeTargetSpec
import qualified Parun.Codec.InstanceOrdinalSpec
import qualified Parun.Codec.InsteadCostSpec
import qualified Parun.Codec.InstructedActSpec
import qualified Parun.Codec.InstructedSpec
import qualified Parun.Codec.InstructionRSpec
import qualified Parun.Codec.InstructionRewriteSpec
import qualified Parun.Codec.InterveningCheckSpec
import qualified Parun.Codec.JoinAttackSpec
import qualified Parun.Codec.JoinedAttackSpec
import qualified Parun.Codec.KeepOneOfTopSpec
import qualified Parun.Codec.KeptDrawUnrevealedSpec
import qualified Parun.Codec.KeywordCostPartSpec
import qualified Parun.Codec.KeywordCostRestrictionSpec
import qualified Parun.Codec.KeywordCostSpec
import qualified Parun.Codec.KeywordCountSpec
import qualified Parun.Codec.KeywordDesignatorSpec
import qualified Parun.Codec.KeywordFamilySpec
import qualified Parun.Codec.KeywordHoldersSpec
import qualified Parun.Codec.KeywordInstanceSpec
import qualified Parun.Codec.KeywordRiderGrantSpec
import qualified Parun.Codec.KeywordSpec
import qualified Parun.Codec.KeywordsAreSpec
import qualified Parun.Codec.KindStepSpec
import qualified Parun.Codec.KindsPutSpec
import qualified Parun.Codec.LabelSpec
import qualified Parun.Codec.LandAllowanceSpec
import qualified Parun.Codec.LandPlayedSpec
import qualified Parun.Codec.LastKnownSpec
import qualified Parun.Codec.LaterPaymentSpec
import qualified Parun.Codec.LayerSpec
import qualified Parun.Codec.LayoutSpec
import qualified Parun.Codec.LeavesTriggerSpec
import qualified Parun.Codec.LeavesZoneTriggerSpec
import qualified Parun.Codec.LeavingPermanentSpec
import qualified Parun.Codec.LeftOutSpec
import qualified Parun.Codec.LeftTheGameSpec
import qualified Parun.Codec.LegalitySpec
import qualified Parun.Codec.LegalityTableSpec
import qualified Parun.Codec.LentKeywordSpec
import qualified Parun.Codec.LethalDamageSpec
import qualified Parun.Codec.LibraryDepartureSpec
import qualified Parun.Codec.LibraryDepthSpec
import qualified Parun.Codec.LibraryPlacementSpec
import qualified Parun.Codec.LibraryPositionSpec
import qualified Parun.Codec.LifeChangeSpec
import qualified Parun.Codec.LifeDirectionSpec
import qualified Parun.Codec.LifeExchangeSpec
import qualified Parun.Codec.LifeGainCauseSpec
import qualified Parun.Codec.LifeGainRSpec
import qualified Parun.Codec.LifeGainRewriteSpec
import qualified Parun.Codec.LifeIsSpec
import qualified Parun.Codec.LifeLossCauseSpec
import qualified Parun.Codec.LifeLossPatternSpec
import qualified Parun.Codec.LifeLossRSpec
import qualified Parun.Codec.LifeLossRewriteSpec
import qualified Parun.Codec.LifeLossSpec
import qualified Parun.Codec.LifePerCounterSpec
import qualified Parun.Codec.LifeTallySpec
import qualified Parun.Codec.LifeTriggerSpec
import qualified Parun.Codec.LimitUnlessSpec
import qualified Parun.Codec.LimitedActSpec
import qualified Parun.Codec.LimitsSpec
import qualified Parun.Codec.LoggedEventSpec
import qualified Parun.Codec.LookAtSpec
import qualified Parun.Codec.LookbackSpec
import qualified Parun.Codec.LookedSpec
import qualified Parun.Codec.LoopMembersSpec
import qualified Parun.Codec.LoopOrderSpec
import qualified Parun.Codec.LoopPickSpec
import qualified Parun.Codec.LoopPoolSpec
import qualified Parun.Codec.LoopTallySpec
import qualified Parun.Codec.LosableDesignationSpec
import qualified Parun.Codec.LoyaltyClauseSpec
import qualified Parun.Codec.LoyaltyGrantSpec
import qualified Parun.Codec.LoyaltyKindSpec
import qualified Parun.Codec.LoyaltySpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.FlashPermissionSpec.spec s
  Parun.Codec.HoldsBoundSpec.spec s
  Parun.Codec.KindStepSpec.spec s
  Parun.Codec.KindsPutSpec.spec s
  Parun.Codec.LeavesTriggerSpec.spec s
  Parun.Codec.LeavingPermanentSpec.spec s
  Parun.Codec.LeavesZoneTriggerSpec.spec s
  Parun.Codec.FlipOutcomeSpec.spec s
  Parun.Codec.KeywordCostRestrictionSpec.spec s
  Parun.Codec.KeywordCostPartSpec.spec s
  Parun.Codec.FormatSpec.spec s
  Parun.Codec.LegalitySpec.spec s
  Parun.Codec.LethalDamageSpec.spec s
  Parun.Codec.LegalityTableSpec.spec s
  Parun.Codec.LentKeywordSpec.spec s
  Parun.Codec.KeepOneOfTopSpec.spec s
  Parun.Codec.KeptDrawUnrevealedSpec.spec s
  Parun.Codec.FromAnywhereSpec.spec s
  Parun.Codec.InstructedActSpec.spec s
  Parun.Codec.InstructedSpec.spec s
  Parun.Codec.FaceDownCharacteristicsSpec.spec s
  Parun.Codec.FaceDownReasonSpec.spec s
  Parun.Codec.FaceDownStateSpec.spec s
  Parun.Codec.FaceSpec.spec s
  Parun.Codec.FacingSpec.spec s
  Parun.Codec.FightSpec.spec s
  Parun.Codec.FilterPerspectiveSpec.spec s
  Parun.Codec.FilterSpec.spec s
  Parun.Codec.FlipCoinSpec.spec s
  Parun.Codec.FlipCountSpec.spec s
  Parun.Codec.FlipStopSpec.spec s
  Parun.Codec.FreeCastSpec.spec s
  Parun.Codec.FloatingCandidateSpec.spec s
  Parun.Codec.ForbidAttackSpec.spec s
  Parun.Codec.ForbidBeingBlockedSpec.spec s
  Parun.Codec.ForEachNumberSpec.spec s
  Parun.Codec.ForEachSpec.spec s
  Parun.Codec.KeywordCostSpec.spec s
  Parun.Codec.FromOutsideTheGameSpec.spec s
  Parun.Codec.FromReferenceSpec.spec s
  Parun.Codec.GainControlSpec.spec s
  Parun.Codec.GameEventSpec.spec s
  Parun.Codec.GameExitSpec.spec s
  Parun.Codec.GameLossRSpec.spec s
  Parun.Codec.ForbiddenActSpec.spec s
  Parun.Codec.ForbiddenCausingSpec.spec s
  Parun.Codec.ForbiddenPaymentSpec.spec s
  Parun.Codec.LimitedActSpec.spec s
  Parun.Codec.GameOutcomeSpec.spec s
  Parun.Codec.GameSettingsSpec.spec s
  Parun.Codec.GateXSpec.spec s
  Parun.Codec.GiftSpec.spec s
  Parun.Codec.GoalSpec.spec s
  Parun.Codec.GrantedAbilitySpec.spec s
  Parun.Codec.GrantLookAtExiledSpec.spec s
  Parun.Codec.GrantCopyCastSpec.spec s
  Parun.Codec.GroupQuantifierSpec.spec s
  Parun.Codec.GrantPlayFromExileSpec.spec s
  Parun.Codec.GuessAnswerSpec.spec s
  Parun.Codec.GrantZoneSpec.spec s
  Parun.Codec.GraveyardOrderSpec.spec s
  Parun.Codec.HalfUnlockedSpec.spec s
  Parun.Codec.HandSightSpec.spec s
  Parun.Codec.HeldBoardSpec.spec s
  Parun.Codec.HandActionSpec.spec s
  Parun.Codec.HandedChoiceSpec.spec s
  Parun.Codec.HexproofExemptionSpec.spec s
  Parun.Codec.HiddenZoneSpec.spec s
  Parun.Codec.HolderSpec.spec s
  Parun.Codec.HopSpec.spec s
  Parun.Codec.HostOfBoundSpec.spec s
  Parun.Codec.HybridSpec.spec s
  Parun.Codec.IgnoredRollSpec.spec s
  Parun.Codec.IfTakenSpec.spec s
  Parun.Codec.InsteadCostSpec.spec s
  Parun.Codec.IgnoredAbilitySpec.spec s
  Parun.Codec.IllegalTargetSpec.spec s
  Parun.Codec.ImpendingSpec.spec s
  Parun.Codec.InherentTriggerSourceSpec.spec s
  Parun.Codec.InitiativeTargetSpec.spec s
  Parun.Codec.InstanceOrdinalSpec.spec s
  Parun.Codec.InZoneSpec.spec s
  Parun.Codec.InstructionRSpec.spec s
  Parun.Codec.InterveningCheckSpec.spec s
  Parun.Codec.InstructionRewriteSpec.spec s
  Parun.Codec.KeywordCountSpec.spec s
  Parun.Codec.KeywordDesignatorSpec.spec s
  Parun.Codec.KeywordRiderGrantSpec.spec s
  Parun.Codec.KeywordFamilySpec.spec s
  Parun.Codec.KeywordHoldersSpec.spec s
  Parun.Codec.KeywordInstanceSpec.spec s
  Parun.Codec.KeywordsAreSpec.spec s
  Parun.Codec.KeywordSpec.spec s
  Parun.Codec.LabelSpec.spec s
  Parun.Codec.LandAllowanceSpec.spec s
  Parun.Codec.LandPlayedSpec.spec s
  Parun.Codec.LastKnownSpec.spec s
  Parun.Codec.LayerSpec.spec s
  Parun.Codec.LayoutSpec.spec s
  Parun.Codec.LeftOutSpec.spec s
  Parun.Codec.LeftTheGameSpec.spec s
  Parun.Codec.LibraryDepartureSpec.spec s
  Parun.Codec.LibraryDepthSpec.spec s
  Parun.Codec.LibraryPlacementSpec.spec s
  Parun.Codec.LibraryPositionSpec.spec s
  Parun.Codec.CostDestinationSpec.spec s
  Parun.Codec.LifeChangeSpec.spec s
  Parun.Codec.LifeGainCauseSpec.spec s
  Parun.Codec.LifeGainRewriteSpec.spec s
  Parun.Codec.LifeGainRSpec.spec s
  Parun.Codec.LifeIsSpec.spec s
  Parun.Codec.LifeLossCauseSpec.spec s
  Parun.Codec.LifeLossPatternSpec.spec s
  Parun.Codec.LifeLossRewriteSpec.spec s
  Parun.Codec.LifeLossRSpec.spec s
  Parun.Codec.LifeExchangeSpec.spec s
  Parun.Codec.LifeLossSpec.spec s
  Parun.Codec.LifePerCounterSpec.spec s
  Parun.Codec.LimitUnlessSpec.spec s
  Parun.Codec.LoggedEventSpec.spec s
  Parun.Codec.LookAtSpec.spec s
  Parun.Codec.GuessSpec.spec s
  Parun.Codec.GuessSubjectSpec.spec s
  Parun.Codec.GuessOverSpec.spec s
  Parun.Codec.LookbackSpec.spec s
  Parun.Codec.LookedSpec.spec s
  Parun.Codec.LosableDesignationSpec.spec s
  Parun.Codec.LoopMembersSpec.spec s
  Parun.Codec.LoopOrderSpec.spec s
  Parun.Codec.LoopPickSpec.spec s
  Parun.Codec.LoopPoolSpec.spec s
  Parun.Codec.LoopTallySpec.spec s
  Parun.Codec.LoyaltyClauseSpec.spec s
  Parun.Codec.LoyaltyGrantSpec.spec s
  Parun.Codec.LoyaltyKindSpec.spec s
  Parun.Codec.LoyaltySpec.spec s
  Parun.Codec.LifeDirectionSpec.spec s
  Parun.Codec.LifeTallySpec.spec s
  Parun.Codec.HappeningSpec.spec s
  Parun.Codec.LifeTriggerSpec.spec s
  Parun.Codec.LaterPaymentSpec.spec s
  Parun.Codec.JoinAttackSpec.spec s
  Parun.Codec.JoinedAttackSpec.spec s
  Parun.Codec.LimitsSpec.spec s
