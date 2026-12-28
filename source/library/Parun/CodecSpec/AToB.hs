{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with A to B.
module Parun.CodecSpec.AToB where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityActSpec
import qualified Parun.Codec.AbilityAddsManaSpec
import qualified Parun.Codec.AbilityKindSpec
import qualified Parun.Codec.AbilityNameSpec
import qualified Parun.Codec.AbilityTraitSpec
import qualified Parun.Codec.AbilityTriggeredSpec
import qualified Parun.Codec.AbilityViewSpec
import qualified Parun.Codec.AbilityWasActivatedSpec
import qualified Parun.Codec.AbilityWatchSpec
import qualified Parun.Codec.AcquisitionSpec
import qualified Parun.Codec.ActOnPermanentsSpec
import qualified Parun.Codec.ActedOnSpec
import qualified Parun.Codec.ActingPermanentSpec
import qualified Parun.Codec.ActivateManaAbilitiesSpec
import qualified Parun.Codec.ActivatedAbilitySourceSpec
import qualified Parun.Codec.ActivatedAbilitySpec
import qualified Parun.Codec.ActivationProhibitionSpec
import qualified Parun.Codec.ActivationRestrictionSpec
import qualified Parun.Codec.ActivationSpec
import qualified Parun.Codec.ActivationsThisTurnSpec
import qualified Parun.Codec.ActivatorSpec
import qualified Parun.Codec.ActiveAttackProhibitionSpec
import qualified Parun.Codec.ActiveAttackRequirementSpec
import qualified Parun.Codec.ActiveBlockRequirementSpec
import qualified Parun.Codec.ActiveCopyCastSpec
import qualified Parun.Codec.ActiveCopySpec
import qualified Parun.Codec.ActiveEvasionSpec
import qualified Parun.Codec.ActiveLaterPaymentSpec
import qualified Parun.Codec.ActiveObjectProhibitionSpec
import qualified Parun.Codec.ActivePlayerEffectSpec
import qualified Parun.Codec.ActiveReplacementSpec
import qualified Parun.Codec.ActiveRuleWaiverSpec
import qualified Parun.Codec.ActorSpec
import qualified Parun.Codec.AffectPlayersSpec
import qualified Parun.Codec.AffectedBySpec
import qualified Parun.Codec.AffectedPlayersSpec
import qualified Parun.Codec.AffectedSpec
import qualified Parun.Codec.AffectedUnlessSpec
import qualified Parun.Codec.AfterObjectTurnSpec
import qualified Parun.Codec.AfterTurnSpec
import qualified Parun.Codec.AgainSpec
import qualified Parun.Codec.AgainstExiledPileSpec
import qualified Parun.Codec.AgainstLastCardExiledWithSpec
import qualified Parun.Codec.AgainstSlotSpec
import qualified Parun.Codec.AggregationSpec
import qualified Parun.Codec.AimedAtSpec
import qualified Parun.Codec.AimedPlayersSpec
import qualified Parun.Codec.AloneAmongSpec
import qualified Parun.Codec.AloneUnlessSpec
import qualified Parun.Codec.AlternativeCostSpec
import qualified Parun.Codec.AlternativeKeywordCostSpec
import qualified Parun.Codec.AmassKindSpec
import qualified Parun.Codec.AnchorSpec
import qualified Parun.Codec.AnnouncedChoiceSpec
import qualified Parun.Codec.AnotherCounterSpec
import qualified Parun.Codec.AnswerSpec
import qualified Parun.Codec.AnyNumberDiscardSpec
import qualified Parun.Codec.AnyNumberMatchingSpec
import qualified Parun.Codec.ArmDelayedTriggerSpec
import qualified Parun.Codec.ArrangeSpec
import qualified Parun.Codec.ArrivalSpec
import qualified Parun.Codec.AsCopySpec
import qualified Parun.Codec.AtMostSpec
import qualified Parun.Codec.AttachAllSpec
import qualified Parun.Codec.AttachBoundSpec
import qualified Parun.Codec.AttachDirectionSpec
import qualified Parun.Codec.AttachRSpec
import qualified Parun.Codec.AttachRestrictionSpec
import qualified Parun.Codec.AttachRewriteSpec
import qualified Parun.Codec.AttachTargetSpec
import qualified Parun.Codec.AttachedToBoundSpec
import qualified Parun.Codec.AttachmentEndSpec
import qualified Parun.Codec.AttachmentTriggerSpec
import qualified Parun.Codec.AttackCompanySpec
import qualified Parun.Codec.AttackCostSpec
import qualified Parun.Codec.AttackCountSpec
import qualified Parun.Codec.AttackLimitScopeSpec
import qualified Parun.Codec.AttackLimitUnlessSpec
import qualified Parun.Codec.AttackMeasureSpec
import qualified Parun.Codec.AttackOptionSpec
import qualified Parun.Codec.AttackRequirementSpec
import qualified Parun.Codec.AttackTargetKindSpec
import qualified Parun.Codec.AttackTargetSpec
import qualified Parun.Codec.AttackTriggerSpec
import qualified Parun.Codec.AttackWindowSpec
import qualified Parun.Codec.AttackedDuringSpec
import qualified Parun.Codec.AttackedSubjectSpec
import qualified Parun.Codec.AttackedTriggerSpec
import qualified Parun.Codec.AttackerBlockedSpec
import qualified Parun.Codec.AttackerDeclaredSpec
import qualified Parun.Codec.AttackerTargetSpec
import qualified Parun.Codec.AttackerTriggerSpec
import qualified Parun.Codec.AttackerUnblockedSpec
import qualified Parun.Codec.AttackersAreSpec
import qualified Parun.Codec.AttackingPlayersSpec
import qualified Parun.Codec.AudienceSpec
import qualified Parun.Codec.AwaitedEventSpec
import qualified Parun.Codec.BackupSpec
import qualified Parun.Codec.BatchingSpec
import qualified Parun.Codec.BattlefieldCandidateSpec
import qualified Parun.Codec.BearersTriggerSpec
import qualified Parun.Codec.BecameAttackedSpec
import qualified Parun.Codec.BecameBlockingSpec
import qualified Parun.Codec.BecameDesignatedSpec
import qualified Parun.Codec.BecameTappedSpec
import qualified Parun.Codec.BecomeCopySpec
import qualified Parun.Codec.BecomesTapStateSpec
import qualified Parun.Codec.BecomesTargetedTriggerSpec
import qualified Parun.Codec.BeginningStepSpec
import qualified Parun.Codec.BeholdSpec
import qualified Parun.Codec.BidSpec
import qualified Parun.Codec.BindAmountSpec
import qualified Parun.Codec.BindLeadersSpec
import qualified Parun.Codec.BindObjectsSpec
import qualified Parun.Codec.BindPlayersSpec
import qualified Parun.Codec.BindingSpec
import qualified Parun.Codec.BlockCompanySpec
import qualified Parun.Codec.BlockCostSpec
import qualified Parun.Codec.BlockCountSpec
import qualified Parun.Codec.BlockPermissionSpec
import qualified Parun.Codec.BlockProducerSpec
import qualified Parun.Codec.BlockRequirementSpec
import qualified Parun.Codec.BlockRoleSpec
import qualified Parun.Codec.BlockStatusSpec
import qualified Parun.Codec.BlockTriggerSpec
import qualified Parun.Codec.BlockersAreSpec
import qualified Parun.Codec.BlocksDeclaredSpec
import qualified Parun.Codec.BoardSpec
import qualified Parun.Codec.BoosterSpec
import qualified Parun.Codec.BoundMeasureSpec
import qualified Parun.Codec.BoundReadingSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.AbilityActSpec.spec s
  Parun.Codec.AbilityAddsManaSpec.spec s
  Parun.Codec.AbilityKindSpec.spec s
  Parun.Codec.AbilityNameSpec.spec s
  Parun.Codec.AbilityTraitSpec.spec s
  Parun.Codec.AbilityTriggeredSpec.spec s
  Parun.Codec.AcquisitionSpec.spec s
  Parun.Codec.ActedOnSpec.spec s
  Parun.Codec.ActingPermanentSpec.spec s
  Parun.Codec.ActivatedAbilitySourceSpec.spec s
  Parun.Codec.ActivatedAbilitySpec.spec s
  Parun.Codec.ActivateManaAbilitiesSpec.spec s
  Parun.Codec.ActOnPermanentsSpec.spec s
  Parun.Codec.ActivationProhibitionSpec.spec s
  Parun.Codec.ActivationRestrictionSpec.spec s
  Parun.Codec.ActivationSpec.spec s
  Parun.Codec.ActivationsThisTurnSpec.spec s
  Parun.Codec.ActivatorSpec.spec s
  Parun.Codec.ActiveAttackProhibitionSpec.spec s
  Parun.Codec.ActiveAttackRequirementSpec.spec s
  Parun.Codec.ActiveBlockRequirementSpec.spec s
  Parun.Codec.ActiveCopySpec.spec s
  Parun.Codec.ActiveCopyCastSpec.spec s
  Parun.Codec.ActiveEvasionSpec.spec s
  Parun.Codec.ActiveLaterPaymentSpec.spec s
  Parun.Codec.ActiveObjectProhibitionSpec.spec s
  Parun.Codec.ActivePlayerEffectSpec.spec s
  Parun.Codec.ActiveReplacementSpec.spec s
  Parun.Codec.ActiveRuleWaiverSpec.spec s
  Parun.Codec.AffectedPlayersSpec.spec s
  Parun.Codec.AffectedSpec.spec s
  Parun.Codec.AffectedUnlessSpec.spec s
  Parun.Codec.AnchorSpec.spec s
  Parun.Codec.AnotherCounterSpec.spec s
  Parun.Codec.AloneAmongSpec.spec s
  Parun.Codec.AloneUnlessSpec.spec s
  Parun.Codec.AffectPlayersSpec.spec s
  Parun.Codec.AffectedBySpec.spec s
  Parun.Codec.AfterObjectTurnSpec.spec s
  Parun.Codec.AfterTurnSpec.spec s
  Parun.Codec.AgainSpec.spec s
  Parun.Codec.AgainstExiledPileSpec.spec s
  Parun.Codec.AtMostSpec.spec s
  Parun.Codec.AgainstLastCardExiledWithSpec.spec s
  Parun.Codec.AgainstSlotSpec.spec s
  Parun.Codec.AggregationSpec.spec s
  Parun.Codec.AimedAtSpec.spec s
  Parun.Codec.AimedPlayersSpec.spec s
  Parun.Codec.AlternativeKeywordCostSpec.spec s
  Parun.Codec.AlternativeCostSpec.spec s
  Parun.Codec.AmassKindSpec.spec s
  Parun.Codec.AnswerSpec.spec s
  Parun.Codec.AnyNumberDiscardSpec.spec s
  Parun.Codec.AnyNumberMatchingSpec.spec s
  Parun.Codec.ArmDelayedTriggerSpec.spec s
  Parun.Codec.ArrivalSpec.spec s
  Parun.Codec.AsCopySpec.spec s
  Parun.Codec.AttachAllSpec.spec s
  Parun.Codec.AttachBoundSpec.spec s
  Parun.Codec.AttachedToBoundSpec.spec s
  Parun.Codec.AttachRestrictionSpec.spec s
  Parun.Codec.AttachTargetSpec.spec s
  Parun.Codec.AttackCostSpec.spec s
  Parun.Codec.AttackCompanySpec.spec s
  Parun.Codec.AttackCountSpec.spec s
  Parun.Codec.AttackMeasureSpec.spec s
  Parun.Codec.AttackTriggerSpec.spec s
  Parun.Codec.AttackWindowSpec.spec s
  Parun.Codec.AttackedSubjectSpec.spec s
  Parun.Codec.AttackedTriggerSpec.spec s
  Parun.Codec.AttackerTargetSpec.spec s
  Parun.Codec.AttackerTriggerSpec.spec s
  Parun.Codec.AttackerBlockedSpec.spec s
  Parun.Codec.AttackerDeclaredSpec.spec s
  Parun.Codec.AttackerUnblockedSpec.spec s
  Parun.Codec.AttackersAreSpec.spec s
  Parun.Codec.AttackingPlayersSpec.spec s
  Parun.Codec.AttackLimitScopeSpec.spec s
  Parun.Codec.AttackLimitUnlessSpec.spec s
  Parun.Codec.AttackOptionSpec.spec s
  Parun.Codec.AttackRequirementSpec.spec s
  Parun.Codec.AttackTargetKindSpec.spec s
  Parun.Codec.AttackedDuringSpec.spec s
  Parun.Codec.AttackTargetSpec.spec s
  Parun.Codec.AudienceSpec.spec s
  Parun.Codec.BackupSpec.spec s
  Parun.Codec.BatchingSpec.spec s
  Parun.Codec.BattlefieldCandidateSpec.spec s
  Parun.Codec.BecameAttackedSpec.spec s
  Parun.Codec.BecameBlockingSpec.spec s
  Parun.Codec.BecameDesignatedSpec.spec s
  Parun.Codec.BecameTappedSpec.spec s
  Parun.Codec.BecomeCopySpec.spec s
  Parun.Codec.BecomesTapStateSpec.spec s
  Parun.Codec.BeginningStepSpec.spec s
  Parun.Codec.BeholdSpec.spec s
  Parun.Codec.BidSpec.spec s
  Parun.Codec.BindAmountSpec.spec s
  Parun.Codec.BindLeadersSpec.spec s
  Parun.Codec.BindObjectsSpec.spec s
  Parun.Codec.BindPlayersSpec.spec s
  Parun.Codec.BindingSpec.spec s
  Parun.Codec.BlockCostSpec.spec s
  Parun.Codec.BlockersAreSpec.spec s
  Parun.Codec.BlockPermissionSpec.spec s
  Parun.Codec.BlockProducerSpec.spec s
  Parun.Codec.BlockRequirementSpec.spec s
  Parun.Codec.BlocksDeclaredSpec.spec s
  Parun.Codec.BlockCompanySpec.spec s
  Parun.Codec.BlockRoleSpec.spec s
  Parun.Codec.BlockStatusSpec.spec s
  Parun.Codec.BoardSpec.spec s
  Parun.Codec.BoosterSpec.spec s
  Parun.Codec.BoundMeasureSpec.spec s
  Parun.Codec.BoundReadingSpec.spec s
  Parun.Codec.AttachRewriteSpec.spec s
  Parun.Codec.AttachRSpec.spec s
  Parun.Codec.AttachDirectionSpec.spec s
  Parun.Codec.AttachmentEndSpec.spec s
  Parun.Codec.AttachmentTriggerSpec.spec s
  Parun.Codec.ActorSpec.spec s
  Parun.Codec.ArrangeSpec.spec s
  Parun.Codec.AbilityViewSpec.spec s
  Parun.Codec.AnnouncedChoiceSpec.spec s
  Parun.Codec.BlockCountSpec.spec s
  Parun.Codec.BlockTriggerSpec.spec s
  Parun.Codec.BearersTriggerSpec.spec s
  Parun.Codec.BecomesTargetedTriggerSpec.spec s
  Parun.Codec.AbilityWasActivatedSpec.spec s
  Parun.Codec.AbilityWatchSpec.spec s
  Parun.Codec.AwaitedEventSpec.spec s
