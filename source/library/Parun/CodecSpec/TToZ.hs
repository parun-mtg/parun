{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with T to Z.
module Parun.CodecSpec.TToZ where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerRoleSpec
import qualified Parun.Codec.TakeExtraTurnSpec
import qualified Parun.Codec.TakingSpec
import qualified Parun.Codec.TapCauseSpec
import qualified Parun.Codec.TapCountSpec
import qualified Parun.Codec.TapForManaSpec
import qualified Parun.Codec.TapForTotalPowerSpec
import qualified Parun.Codec.TapKeywordSpec
import qualified Parun.Codec.TapPermanentsSpec
import qualified Parun.Codec.TapSpec
import qualified Parun.Codec.TapStateSpec
import qualified Parun.Codec.TappedForKeywordSpec
import qualified Parun.Codec.TappedForManaSpec
import qualified Parun.Codec.TappedForManaTriggerSpec
import qualified Parun.Codec.TappedIsSpec
import qualified Parun.Codec.TappedPermanentSpec
import qualified Parun.Codec.TappedToPaySpec
import qualified Parun.Codec.TargetCountSpec
import qualified Parun.Codec.TargetRestrictionSpec
import qualified Parun.Codec.TargetSelectionSpec
import qualified Parun.Codec.TargetSlotSpec
import qualified Parun.Codec.TargetStanceSpec
import qualified Parun.Codec.TargetedSubjectSpec
import qualified Parun.Codec.TeamIdSpec
import qualified Parun.Codec.TeamsSpec
import qualified Parun.Codec.TextBoxMoveSpec
import qualified Parun.Codec.TextWordSpec
import qualified Parun.Codec.TheseDiscardSpec
import qualified Parun.Codec.TimedSpec
import qualified Parun.Codec.TimesHappenedSpec
import qualified Parun.Codec.TimesSpec
import qualified Parun.Codec.TimestampSpec
import qualified Parun.Codec.TogetherSpec
import qualified Parun.Codec.TokenPatternSpec
import qualified Parun.Codec.TokenRSpec
import qualified Parun.Codec.TopOfLibrarySpec
import qualified Parun.Codec.TopOfLibraryUntilSpec
import qualified Parun.Codec.TotalCapSpec
import qualified Parun.Codec.TotalPowerActSpec
import qualified Parun.Codec.ToughnessSpec
import qualified Parun.Codec.TrackerChangeSpec
import qualified Parun.Codec.TrackerPlaceSpec
import qualified Parun.Codec.TrackerSpec
import qualified Parun.Codec.TrackerTriggerSpec
import qualified Parun.Codec.TraitSpec
import qualified Parun.Codec.TransformRSpec
import qualified Parun.Codec.TransformRewriteSpec
import qualified Parun.Codec.TransformSpec
import qualified Parun.Codec.TransformTriggerSpec
import qualified Parun.Codec.TransformedSpec
import qualified Parun.Codec.TriggerAbilityOfSpec
import qualified Parun.Codec.TriggerChoiceSpec
import qualified Parun.Codec.TriggerConditionSpec
import qualified Parun.Codec.TriggerFrequencySpec
import qualified Parun.Codec.TriggerLimitSpec
import qualified Parun.Codec.TriggerSourceSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec
import qualified Parun.Codec.TriggeredAbilitySpec
import qualified Parun.Codec.TriggeringMoveSpec
import qualified Parun.Codec.TurnFaceDownSpec
import qualified Parun.Codec.TurnScopeSpec
import qualified Parun.Codec.TurnUpEventSpec
import qualified Parun.Codec.TurnUpProcedureSpec
import qualified Parun.Codec.TurnUpRSpec
import qualified Parun.Codec.TurnUpRewriteSpec
import qualified Parun.Codec.TurnedFaceUpSpec
import qualified Parun.Codec.TurnedFaceUpTriggerSpec
import qualified Parun.Codec.TurnedUpOffDeckSpec
import qualified Parun.Codec.TypeLineSpec
import qualified Parun.Codec.TypesAreSpec
import qualified Parun.Codec.UnblockedTriggerSpec
import qualified Parun.Codec.UnblockingSpec
import qualified Parun.Codec.UndesignateSpec
import qualified Parun.Codec.UndoingSpec
import qualified Parun.Codec.UntapHoldSpec
import qualified Parun.Codec.UntapRSpec
import qualified Parun.Codec.UntapRestrictionSpec
import qualified Parun.Codec.UntapRewriteSpec
import qualified Parun.Codec.UntapScopeSpec
import qualified Parun.Codec.UntapSpec
import qualified Parun.Codec.UntargetableSpec
import qualified Parun.Codec.UntilPaidSpec
import qualified Parun.Codec.UpToCastsSpec
import qualified Parun.Codec.UsesSpec
import qualified Parun.Codec.VanguardSpec
import qualified Parun.Codec.VanillaCreatureTokenSpec
import qualified Parun.Codec.VentureMarkerEnteredSpec
import qualified Parun.Codec.ViewIsSpec
import qualified Parun.Codec.ViewpointSpec
import qualified Parun.Codec.VisitRollSpec
import qualified Parun.Codec.VoteFinishedSpec
import qualified Parun.Codec.VoteSpec
import qualified Parun.Codec.VotedSpec
import qualified Parun.Codec.WaiveRuleSpec
import qualified Parun.Codec.WardSpec
import qualified Parun.Codec.WatchedAbilitySpec
import qualified Parun.Codec.WeightsSpec
import qualified Parun.Codec.WhenSpec
import qualified Parun.Codec.WhenSpentSpec
import qualified Parun.Codec.WhichCountersSpec
import qualified Parun.Codec.WhichTurnSpec
import qualified Parun.Codec.WhileLimitSpec
import qualified Parun.Codec.WhileSpec
import qualified Parun.Codec.WithCountersSpec
import qualified Parun.Codec.WordFamilySpec
import qualified Parun.Codec.ZoneChangePatternSpec
import qualified Parun.Codec.ZoneChangeRSpec
import qualified Parun.Codec.ZoneChangeSpec
import qualified Parun.Codec.ZonePairSpec
import qualified Parun.Codec.ZonePermissionSpec
import qualified Parun.Codec.ZoneScopeSpec
import qualified Parun.Codec.ZoneSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.TargetedSubjectSpec.spec s
  Parun.Codec.TrackerChangeSpec.spec s
  Parun.Codec.TrackerPlaceSpec.spec s
  Parun.Codec.TrackerTriggerSpec.spec s
  Parun.Codec.TransformRSpec.spec s
  Parun.Codec.TransformSpec.spec s
  Parun.Codec.TransformRewriteSpec.spec s
  Parun.Codec.TransformTriggerSpec.spec s
  Parun.Codec.UntilPaidSpec.spec s
  Parun.Codec.UpToCastsSpec.spec s
  Parun.Codec.TappedForManaTriggerSpec.spec s
  Parun.Codec.TappedPermanentSpec.spec s
  Parun.Codec.TimesHappenedSpec.spec s
  Parun.Codec.ViewpointSpec.spec s
  Parun.Codec.VisitRollSpec.spec s
  Parun.Codec.WhichTurnSpec.spec s
  Parun.Codec.TurnedUpOffDeckSpec.spec s
  Parun.Codec.TextBoxMoveSpec.spec s
  Parun.Codec.TextWordSpec.spec s
  Parun.Codec.WordFamilySpec.spec s
  Parun.Codec.TakeExtraTurnSpec.spec s
  Parun.Codec.TakingSpec.spec s
  Parun.Codec.TapSpec.spec s
  Parun.Codec.TapCountSpec.spec s
  Parun.Codec.TapKeywordSpec.spec s
  Parun.Codec.TapForManaSpec.spec s
  Parun.Codec.TapForTotalPowerSpec.spec s
  Parun.Codec.TappedForManaSpec.spec s
  Parun.Codec.TappedForKeywordSpec.spec s
  Parun.Codec.TappedToPaySpec.spec s
  Parun.Codec.TappedIsSpec.spec s
  Parun.Codec.TapPermanentsSpec.spec s
  Parun.Codec.TapStateSpec.spec s
  Parun.Codec.TapCauseSpec.spec s
  Parun.Codec.TargetCountSpec.spec s
  Parun.Codec.TargetRestrictionSpec.spec s
  Parun.Codec.TargetSelectionSpec.spec s
  Parun.Codec.TargetSlotSpec.spec s
  Parun.Codec.TargetStanceSpec.spec s
  Parun.Codec.TeamIdSpec.spec s
  Parun.Codec.TeamsSpec.spec s
  Parun.Codec.TheseDiscardSpec.spec s
  Parun.Codec.TimedSpec.spec s
  Parun.Codec.TimesSpec.spec s
  Parun.Codec.TimestampSpec.spec s
  Parun.Codec.TogetherSpec.spec s
  Parun.Codec.TokenPatternSpec.spec s
  Parun.Codec.TokenRSpec.spec s
  Parun.Codec.TopOfLibrarySpec.spec s
  Parun.Codec.TopOfLibraryUntilSpec.spec s
  Parun.Codec.TotalCapSpec.spec s
  Parun.Codec.TrackerSpec.spec s
  Parun.Codec.TotalPowerActSpec.spec s
  Parun.Codec.ToughnessSpec.spec s
  Parun.Codec.TraitSpec.spec s
  Parun.Codec.TransformedSpec.spec s
  Parun.Codec.TriggerAbilityOfSpec.spec s
  Parun.Codec.TriggerChoiceSpec.spec s
  Parun.Codec.TriggerConditionSpec.spec s
  Parun.Codec.TriggeredAbilitySourceSpec.spec s
  Parun.Codec.TriggeredAbilitySpec.spec s
  Parun.Codec.TriggeringMoveSpec.spec s
  Parun.Codec.TriggerFrequencySpec.spec s
  Parun.Codec.TriggerLimitSpec.spec s
  Parun.Codec.WatchedAbilitySpec.spec s
  Parun.Codec.WeightsSpec.spec s
  Parun.Codec.TriggerSourceSpec.spec s
  Parun.Codec.TurnedFaceUpSpec.spec s
  Parun.Codec.TurnedFaceUpTriggerSpec.spec s
  Parun.Codec.TurnFaceDownSpec.spec s
  Parun.Codec.PlayerRoleSpec.spec s
  Parun.Codec.TurnScopeSpec.spec s
  Parun.Codec.TurnUpEventSpec.spec s
  Parun.Codec.TurnUpProcedureSpec.spec s
  Parun.Codec.TurnUpRewriteSpec.spec s
  Parun.Codec.TurnUpRSpec.spec s
  Parun.Codec.TypeLineSpec.spec s
  Parun.Codec.TypesAreSpec.spec s
  Parun.Codec.UnblockedTriggerSpec.spec s
  Parun.Codec.UnblockingSpec.spec s
  Parun.Codec.UndesignateSpec.spec s
  Parun.Codec.UndoingSpec.spec s
  Parun.Codec.UntapHoldSpec.spec s
  Parun.Codec.UntapRestrictionSpec.spec s
  Parun.Codec.UntapRewriteSpec.spec s
  Parun.Codec.UntapScopeSpec.spec s
  Parun.Codec.UntargetableSpec.spec s
  Parun.Codec.UntapRSpec.spec s
  Parun.Codec.UntapSpec.spec s
  Parun.Codec.UsesSpec.spec s
  Parun.Codec.VanguardSpec.spec s
  Parun.Codec.VanillaCreatureTokenSpec.spec s
  Parun.Codec.VentureMarkerEnteredSpec.spec s
  Parun.Codec.ViewIsSpec.spec s
  Parun.Codec.VoteFinishedSpec.spec s
  Parun.Codec.VotedSpec.spec s
  Parun.Codec.VoteSpec.spec s
  Parun.Codec.WaiveRuleSpec.spec s
  Parun.Codec.WardSpec.spec s
  Parun.Codec.WhenSpec.spec s
  Parun.Codec.WhenSpentSpec.spec s
  Parun.Codec.WhichCountersSpec.spec s
  Parun.Codec.WhileLimitSpec.spec s
  Parun.Codec.WhileSpec.spec s
  Parun.Codec.WithCountersSpec.spec s
  Parun.Codec.ZoneChangePatternSpec.spec s
  Parun.Codec.ZoneChangeRSpec.spec s
  Parun.Codec.ZoneChangeSpec.spec s
  Parun.Codec.ZonePairSpec.spec s
  Parun.Codec.ZonePermissionSpec.spec s
  Parun.Codec.ZoneScopeSpec.spec s
  Parun.Codec.ZoneSpec.spec s
