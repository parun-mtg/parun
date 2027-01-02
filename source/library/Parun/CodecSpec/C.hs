{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with C.
module Parun.CodecSpec.C where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CandidateIdSpec
import qualified Parun.Codec.CandidateScopeSpec
import qualified Parun.Codec.CantAttackPlayerSpec
import qualified Parun.Codec.CantBeBlockedBySpec
import qualified Parun.Codec.CantBlockCreaturesSpec
import qualified Parun.Codec.CantSearchLibrariesSpec
import qualified Parun.Codec.CardAbilitiesSpec
import qualified Parun.Codec.CardArrivedInSpec
import qualified Parun.Codec.CardGuessSpec
import qualified Parun.Codec.CardNameSpec
import qualified Parun.Codec.CardSelectionSpec
import qualified Parun.Codec.CardSpec
import qualified Parun.Codec.CardTallySpec
import qualified Parun.Codec.CardTypeOfferSpec
import qualified Parun.Codec.CardTypeSpec
import qualified Parun.Codec.CardsFromHandSpec
import qualified Parun.Codec.CastFromSpec
import qualified Parun.Codec.CastFromZoneSpec
import qualified Parun.Codec.CastObligationSpec
import qualified Parun.Codec.CastOfferSpec
import qualified Parun.Codec.CastOriginSpec
import qualified Parun.Codec.CastRepetitionSpec
import qualified Parun.Codec.CastUnderWaySpec
import qualified Parun.Codec.CastWindowSpec
import qualified Parun.Codec.CastingPermissionSpec
import qualified Parun.Codec.CastingRestrictionSpec
import qualified Parun.Codec.CastingSpec
import qualified Parun.Codec.CastsCountedSpec
import qualified Parun.Codec.CasualtySpec
import qualified Parun.Codec.CausedActSpec
import qualified Parun.Codec.CausingEntrySpec
import qualified Parun.Codec.CeilingSpanSpec
import qualified Parun.Codec.ChangeCommanderSpec
import qualified Parun.Codec.ChangeCountSpec
import qualified Parun.Codec.ChangeModeSpec
import qualified Parun.Codec.ChangeTextSpec
import qualified Parun.Codec.ChangeWordSpec
import qualified Parun.Codec.ChaosCauseSpec
import qualified Parun.Codec.ChapterMomentSpec
import qualified Parun.Codec.CharacteristicColorsSpec
import qualified Parun.Codec.CharacteristicGuessSpec
import qualified Parun.Codec.CharacteristicPTSpec
import qualified Parun.Codec.CheckSpec
import qualified Parun.Codec.ChoiceDistinctSpec
import qualified Parun.Codec.ChoiceOfCountersSpec
import qualified Parun.Codec.ChoiceOrdinalSpec
import qualified Parun.Codec.ChoiceReadingSpec
import qualified Parun.Codec.ChoicesSpec
import qualified Parun.Codec.ChooseBetweenSpec
import qualified Parun.Codec.ChooseCastSpellSpec
import qualified Parun.Codec.ChooseCounterKindSpec
import qualified Parun.Codec.ChooseDamageSourceSpec
import qualified Parun.Codec.ChooseGroupSpec
import qualified Parun.Codec.ChooseInsteadSpec
import qualified Parun.Codec.ChooseNumberSpec
import qualified Parun.Codec.ChoosePawprintsSpec
import qualified Parun.Codec.ChoosePermanentsSpec
import qualified Parun.Codec.ChoosePlayerAtRandomSpec
import qualified Parun.Codec.ChoosePlayerSpec
import qualified Parun.Codec.ChooserSpec
import qualified Parun.Codec.ChosenCardFromAmongSpec
import qualified Parun.Codec.ChosenCardInGraveyardSpec
import qualified Parun.Codec.ChosenCardInHandSpec
import qualified Parun.Codec.ChosenQualitySpec
import qualified Parun.Codec.ClashSpec
import qualified Parun.Codec.ClassLevelChangeSpec
import qualified Parun.Codec.ClassLevelSpec
import qualified Parun.Codec.ClauseIndexSpec
import qualified Parun.Codec.ClauseSpec
import qualified Parun.Codec.CloakSpec
import qualified Parun.Codec.CoEnteringSpec
import qualified Parun.Codec.CoinFaceSpec
import qualified Parun.Codec.CoinFlipTriggerSpec
import qualified Parun.Codec.CoinFlippedSpec
import qualified Parun.Codec.CoinReadingSpec
import qualified Parun.Codec.ColorAmongSpec
import qualified Parun.Codec.ColorScopeSpec
import qualified Parun.Codec.ColorSpec
import qualified Parun.Codec.ColorSpreadSpec
import qualified Parun.Codec.ColorWordingSpec
import qualified Parun.Codec.ColorlessOptionSpec
import qualified Parun.Codec.CombatDamageAmountSpec
import qualified Parun.Codec.CombatDamageObligationSpec
import qualified Parun.Codec.CombatDamageOptionSpec
import qualified Parun.Codec.CombatDeclarationSpec
import qualified Parun.Codec.CombatPartSpec
import qualified Parun.Codec.CombatRestrictionSpec
import qualified Parun.Codec.CombatStepSpec
import qualified Parun.Codec.CombineSpec
import qualified Parun.Codec.CommanderChangeSpec
import qualified Parun.Codec.CommanderColorsSpec
import qualified Parun.Codec.CommanderLifeSpec
import qualified Parun.Codec.CommittedCrimeSpec
import qualified Parun.Codec.CompanionConditionSpec
import qualified Parun.Codec.CompanionUseSpec
import qualified Parun.Codec.CompanyCountSpec
import qualified Parun.Codec.ComparedToSpec
import qualified Parun.Codec.ComparesSpec
import qualified Parun.Codec.ComparisonSpec
import qualified Parun.Codec.CompletedDungeonSpec
import qualified Parun.Codec.ComputedLifeSpec
import qualified Parun.Codec.ConditionSpec
import qualified Parun.Codec.ConjureCardsSpec
import qualified Parun.Codec.ConjureDestinationSpec
import qualified Parun.Codec.ConjurePartSpec
import qualified Parun.Codec.ConjureSpec
import qualified Parun.Codec.ControlChangedSpec
import qualified Parun.Codec.ControlDirectionSpec
import qualified Parun.Codec.ControlMarginSpec
import qualified Parun.Codec.ControlPlayerNextSpec
import qualified Parun.Codec.ControlPlayerSpec
import qualified Parun.Codec.ControlSidesSpec
import qualified Parun.Codec.ControlSlotsSpec
import qualified Parun.Codec.ControlSpanSpec
import qualified Parun.Codec.ControlSubjectSpec
import qualified Parun.Codec.ControlTriggerSpec
import qualified Parun.Codec.ControllerGrantSpec
import qualified Parun.Codec.ControllerRelationSpec
import qualified Parun.Codec.ConvokingSpec
import qualified Parun.Codec.CopiedFromSpec
import qualified Parun.Codec.CopiesSpec
import qualified Parun.Codec.CopyChoiceSpec
import qualified Parun.Codec.CopyClauseSpec
import qualified Parun.Codec.CopyDomainSpec
import qualified Parun.Codec.CopyExceptionSpec
import qualified Parun.Codec.CopyOriginalSpec
import qualified Parun.Codec.CopyPowerToughnessSpec
import qualified Parun.Codec.CopyRecipientSpec
import qualified Parun.Codec.CopyStackObjectSpec
import qualified Parun.Codec.CopyTargetsSpec
import qualified Parun.Codec.CopyabilitySpec
import qualified Parun.Codec.CostAmountSpec
import qualified Parun.Codec.CostAnswerSpec
import qualified Parun.Codec.CostAnsweredSpec
import qualified Parun.Codec.CostAnsweredTriggerSpec
import qualified Parun.Codec.CostBasisSpec
import qualified Parun.Codec.CostChangeSpec
import qualified Parun.Codec.CostChoiceSpec
import qualified Parun.Codec.CostComponentSpec
import qualified Parun.Codec.CostDirectionSpec
import qualified Parun.Codec.CostKeywordSpec
import qualified Parun.Codec.CostModifierSpec
import qualified Parun.Codec.CostOfferSpec
import qualified Parun.Codec.CostPortionSpec
import qualified Parun.Codec.CostReductionSpec
import qualified Parun.Codec.CostScaleSpec
import qualified Parun.Codec.CostSpec
import qualified Parun.Codec.CostSubjectSpec
import qualified Parun.Codec.CostSymbolsSpec
import qualified Parun.Codec.CostedSpecialActionSpec
import qualified Parun.Codec.CouldProduceSpec
import qualified Parun.Codec.CountIsSpec
import qualified Parun.Codec.CountSpec
import qualified Parun.Codec.CountedAgainstSpec
import qualified Parun.Codec.CountedDiscardSpec
import qualified Parun.Codec.CountedLoyaltySpec
import qualified Parun.Codec.CounterActSpec
import qualified Parun.Codec.CounterChangeSpec
import qualified Parun.Codec.CounterDestinationSpec
import qualified Parun.Codec.CounterGroupingSpec
import qualified Parun.Codec.CounterHolderSpec
import qualified Parun.Codec.CounterKindSpec
import qualified Parun.Codec.CounterKindsFromSpec
import qualified Parun.Codec.CounterLimitSpec
import qualified Parun.Codec.CounterLinkedSpec
import qualified Parun.Codec.CounterLossRSpec
import qualified Parun.Codec.CounterMotionSpec
import qualified Parun.Codec.CounterNameSpec
import qualified Parun.Codec.CounterPatternSpec
import qualified Parun.Codec.CounterProhibitionSpec
import qualified Parun.Codec.CounterRSpec
import qualified Parun.Codec.CounterRestrictionSpec
import qualified Parun.Codec.CounterSpec
import qualified Parun.Codec.CounterSpreadSpec
import qualified Parun.Codec.CounterSubjectSpec
import qualified Parun.Codec.CounterTriggerSpec
import qualified Parun.Codec.CounterabilitySpec
import qualified Parun.Codec.CounteredEndSpec
import qualified Parun.Codec.CounteringRSpec
import qualified Parun.Codec.CounteringSpec
import qualified Parun.Codec.CounteringTriggerSpec
import qualified Parun.Codec.CountersAreSpec
import qualified Parun.Codec.CountersFromPermanentsSpec
import qualified Parun.Codec.CountersOnPayerSpec
import qualified Parun.Codec.CountersOnThisSpec
import qualified Parun.Codec.CountersPlacedSpec
import qualified Parun.Codec.CraftSpec
import qualified Parun.Codec.CreateCopySpec
import qualified Parun.Codec.CreateEmblemSpec
import qualified Parun.Codec.CreatePartSpec
import qualified Parun.Codec.CreateSpec
import qualified Parun.Codec.CrewRoleSpec
import qualified Parun.Codec.CrewSpec
import qualified Parun.Codec.CrewerTriggerSpec
import qualified Parun.Codec.CrewingSpec
import qualified Parun.Codec.CrownSpec
import qualified Parun.Codec.CrownedSpec
import qualified Parun.Codec.CyclingSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.CharacteristicGuessSpec.spec s
  Parun.Codec.CombatDeclarationSpec.spec s
  Parun.Codec.CombatPartSpec.spec s
  Parun.Codec.CandidateIdSpec.spec s
  Parun.Codec.CantAttackPlayerSpec.spec s
  Parun.Codec.CantBeBlockedBySpec.spec s
  Parun.Codec.CantBlockCreaturesSpec.spec s
  Parun.Codec.CantSearchLibrariesSpec.spec s
  Parun.Codec.CardArrivedInSpec.spec s
  Parun.Codec.CardGuessSpec.spec s
  Parun.Codec.CardNameSpec.spec s
  Parun.Codec.CardSpec.spec s
  Parun.Codec.CardTypeOfferSpec.spec s
  Parun.Codec.CardTypeSpec.spec s
  Parun.Codec.CastFromSpec.spec s
  Parun.Codec.CastFromZoneSpec.spec s
  Parun.Codec.CastOriginSpec.spec s
  Parun.Codec.CastingPermissionSpec.spec s
  Parun.Codec.CastingRestrictionSpec.spec s
  Parun.Codec.CastingSpec.spec s
  Parun.Codec.CastObligationSpec.spec s
  Parun.Codec.CastOfferSpec.spec s
  Parun.Codec.CastRepetitionSpec.spec s
  Parun.Codec.CardTallySpec.spec s
  Parun.Codec.CastWindowSpec.spec s
  Parun.Codec.CastsCountedSpec.spec s
  Parun.Codec.ChangeWordSpec.spec s
  Parun.Codec.ChangeTextSpec.spec s
  Parun.Codec.CharacteristicColorsSpec.spec s
  Parun.Codec.CharacteristicPTSpec.spec s
  Parun.Codec.CheckSpec.spec s
  Parun.Codec.ChoicesSpec.spec s
  Parun.Codec.ChooseBetweenSpec.spec s
  Parun.Codec.ChooseInsteadSpec.spec s
  Parun.Codec.ChooseNumberSpec.spec s
  Parun.Codec.ChoosePawprintsSpec.spec s
  Parun.Codec.ChooseCastSpellSpec.spec s
  Parun.Codec.ChooseCounterKindSpec.spec s
  Parun.Codec.ChooseDamageSourceSpec.spec s
  Parun.Codec.ChooseGroupSpec.spec s
  Parun.Codec.ChoosePermanentsSpec.spec s
  Parun.Codec.ChoosePlayerAtRandomSpec.spec s
  Parun.Codec.ChoosePlayerSpec.spec s
  Parun.Codec.ChooserSpec.spec s
  Parun.Codec.ChosenCardFromAmongSpec.spec s
  Parun.Codec.ChosenCardInGraveyardSpec.spec s
  Parun.Codec.ChosenCardInHandSpec.spec s
  Parun.Codec.ChosenQualitySpec.spec s
  Parun.Codec.ClashSpec.spec s
  Parun.Codec.ClassLevelChangeSpec.spec s
  Parun.Codec.ClassLevelSpec.spec s
  Parun.Codec.ClauseIndexSpec.spec s
  Parun.Codec.ClauseSpec.spec s
  Parun.Codec.CloakSpec.spec s
  Parun.Codec.CoEnteringSpec.spec s
  Parun.Codec.CoinFaceSpec.spec s
  Parun.Codec.CoinFlippedSpec.spec s
  Parun.Codec.CoinReadingSpec.spec s
  Parun.Codec.ColorAmongSpec.spec s
  Parun.Codec.ColorScopeSpec.spec s
  Parun.Codec.CeilingSpanSpec.spec s
  Parun.Codec.ChangeCountSpec.spec s
  Parun.Codec.ChangeModeSpec.spec s
  Parun.Codec.ChoiceDistinctSpec.spec s
  Parun.Codec.ChoiceOfCountersSpec.spec s
  Parun.Codec.ColorlessOptionSpec.spec s
  Parun.Codec.ChoiceOrdinalSpec.spec s
  Parun.Codec.ChoiceReadingSpec.spec s
  Parun.Codec.ColorSpec.spec s
  Parun.Codec.ColorSpreadSpec.spec s
  Parun.Codec.ColorWordingSpec.spec s
  Parun.Codec.CombatRestrictionSpec.spec s
  Parun.Codec.CombatStepSpec.spec s
  Parun.Codec.CombineSpec.spec s
  Parun.Codec.CompanionConditionSpec.spec s
  Parun.Codec.CompanionUseSpec.spec s
  Parun.Codec.ComparesSpec.spec s
  Parun.Codec.ComparedToSpec.spec s
  Parun.Codec.CompanyCountSpec.spec s
  Parun.Codec.ComparisonSpec.spec s
  Parun.Codec.CompletedDungeonSpec.spec s
  Parun.Codec.ConditionSpec.spec s
  Parun.Codec.ConjureCardsSpec.spec s
  Parun.Codec.ConjureDestinationSpec.spec s
  Parun.Codec.CardSelectionSpec.spec s
  Parun.Codec.ConjurePartSpec.spec s
  Parun.Codec.ConjureSpec.spec s
  Parun.Codec.ControlChangedSpec.spec s
  Parun.Codec.ControlDirectionSpec.spec s
  Parun.Codec.ControlMarginSpec.spec s
  Parun.Codec.ControllerGrantSpec.spec s
  Parun.Codec.ControllerRelationSpec.spec s
  Parun.Codec.ControlPlayerNextSpec.spec s
  Parun.Codec.ControlPlayerSpec.spec s
  Parun.Codec.ControlSpanSpec.spec s
  Parun.Codec.ControlSidesSpec.spec s
  Parun.Codec.ControlSlotsSpec.spec s
  Parun.Codec.ControlSubjectSpec.spec s
  Parun.Codec.ControlTriggerSpec.spec s
  Parun.Codec.ConvokingSpec.spec s
  Parun.Codec.CopiedFromSpec.spec s
  Parun.Codec.CopiesSpec.spec s
  Parun.Codec.CopyClauseSpec.spec s
  Parun.Codec.CopyExceptionSpec.spec s
  Parun.Codec.CopyPowerToughnessSpec.spec s
  Parun.Codec.CopyOriginalSpec.spec s
  Parun.Codec.CopyRecipientSpec.spec s
  Parun.Codec.CopyDomainSpec.spec s
  Parun.Codec.CopyStackObjectSpec.spec s
  Parun.Codec.CopyTargetsSpec.spec s
  Parun.Codec.CopyabilitySpec.spec s
  Parun.Codec.CostAmountSpec.spec s
  Parun.Codec.CostAnswerSpec.spec s
  Parun.Codec.CostAnsweredSpec.spec s
  Parun.Codec.CostAnsweredTriggerSpec.spec s
  Parun.Codec.CostBasisSpec.spec s
  Parun.Codec.CostChangeSpec.spec s
  Parun.Codec.CostChoiceSpec.spec s
  Parun.Codec.CostComponentSpec.spec s
  Parun.Codec.CostDirectionSpec.spec s
  Parun.Codec.CostKeywordSpec.spec s
  Parun.Codec.CostModifierSpec.spec s
  Parun.Codec.CostOfferSpec.spec s
  Parun.Codec.CostReductionSpec.spec s
  Parun.Codec.CostScaleSpec.spec s
  Parun.Codec.CostSymbolsSpec.spec s
  Parun.Codec.CostPortionSpec.spec s
  Parun.Codec.CostSpec.spec s
  Parun.Codec.CostSubjectSpec.spec s
  Parun.Codec.CostedSpecialActionSpec.spec s
  Parun.Codec.CouldProduceSpec.spec s
  Parun.Codec.CountedDiscardSpec.spec s
  Parun.Codec.CounterabilitySpec.spec s
  Parun.Codec.CountedLoyaltySpec.spec s
  Parun.Codec.CounterActSpec.spec s
  Parun.Codec.CounterChangeSpec.spec s
  Parun.Codec.CounterDestinationSpec.spec s
  Parun.Codec.CounteredEndSpec.spec s
  Parun.Codec.CounteringSpec.spec s
  Parun.Codec.CounteringRSpec.spec s
  Parun.Codec.CounterKindSpec.spec s
  Parun.Codec.CounterNameSpec.spec s
  Parun.Codec.CounterPatternSpec.spec s
  Parun.Codec.CounterGroupingSpec.spec s
  Parun.Codec.CounterHolderSpec.spec s
  Parun.Codec.CounterKindsFromSpec.spec s
  Parun.Codec.CounteringTriggerSpec.spec s
  Parun.Codec.CounterMotionSpec.spec s
  Parun.Codec.CounterTriggerSpec.spec s
  Parun.Codec.CountersPlacedSpec.spec s
  Parun.Codec.CounterProhibitionSpec.spec s
  Parun.Codec.CounterLimitSpec.spec s
  Parun.Codec.CounterRestrictionSpec.spec s
  Parun.Codec.CounterRSpec.spec s
  Parun.Codec.CountersAreSpec.spec s
  Parun.Codec.CountersFromPermanentsSpec.spec s
  Parun.Codec.CountersOnPayerSpec.spec s
  Parun.Codec.CountersOnThisSpec.spec s
  Parun.Codec.CounterSpec.spec s
  Parun.Codec.CounterSpreadSpec.spec s
  Parun.Codec.CounterSubjectSpec.spec s
  Parun.Codec.CountIsSpec.spec s
  Parun.Codec.CountSpec.spec s
  Parun.Codec.CountedAgainstSpec.spec s
  Parun.Codec.CraftSpec.spec s
  Parun.Codec.CreateCopySpec.spec s
  Parun.Codec.CreateEmblemSpec.spec s
  Parun.Codec.CreatePartSpec.spec s
  Parun.Codec.CreateSpec.spec s
  Parun.Codec.CrewRoleSpec.spec s
  Parun.Codec.CrewerTriggerSpec.spec s
  Parun.Codec.CoinFlipTriggerSpec.spec s
  Parun.Codec.CrewingSpec.spec s
  Parun.Codec.CyclingSpec.spec s
  Parun.Codec.ChangeCommanderSpec.spec s
  Parun.Codec.CommanderChangeSpec.spec s
  Parun.Codec.CommanderColorsSpec.spec s
  Parun.Codec.CommanderLifeSpec.spec s
  Parun.Codec.ComputedLifeSpec.spec s
  Parun.Codec.CrewSpec.spec s
  Parun.Codec.CrownSpec.spec s
  Parun.Codec.CrownedSpec.spec s
  Parun.Codec.CasualtySpec.spec s
  Parun.Codec.CardsFromHandSpec.spec s
  Parun.Codec.CardAbilitiesSpec.spec s
  Parun.Codec.CounterLinkedSpec.spec s
  Parun.Codec.CommittedCrimeSpec.spec s
  Parun.Codec.CausedActSpec.spec s
  Parun.Codec.CausingEntrySpec.spec s
  Parun.Codec.CounterLossRSpec.spec s
  Parun.Codec.CopyChoiceSpec.spec s
  Parun.Codec.CandidateScopeSpec.spec s
  Parun.Codec.CombatDamageAmountSpec.spec s
  Parun.Codec.CombatDamageOptionSpec.spec s
  Parun.Codec.CastUnderWaySpec.spec s
  Parun.Codec.CombatDamageObligationSpec.spec s
  Parun.Codec.ChaosCauseSpec.spec s
  Parun.Codec.ChapterMomentSpec.spec s
