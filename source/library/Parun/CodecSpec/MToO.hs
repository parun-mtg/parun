{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with M to O.
module Parun.CodecSpec.MToO where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.MakeForetoldSpec
import qualified Parun.Codec.ManaAbilityResolvedSpec
import qualified Parun.Codec.ManaAddedCauseSpec
import qualified Parun.Codec.ManaAddedSpec
import qualified Parun.Codec.ManaAdditionSpec
import qualified Parun.Codec.ManaAmongSpec
import qualified Parun.Codec.ManaCostOfSpec
import qualified Parun.Codec.ManaCostSourceSpec
import qualified Parun.Codec.ManaCostSpec
import qualified Parun.Codec.ManaCountSpec
import qualified Parun.Codec.ManaFilterSpec
import qualified Parun.Codec.ManaInsteadSpec
import qualified Parun.Codec.ManaProducerSpec
import qualified Parun.Codec.ManaProductionSpec
import qualified Parun.Codec.ManaRSpec
import qualified Parun.Codec.ManaRestrictionSpec
import qualified Parun.Codec.ManaRetentionSpec
import qualified Parun.Codec.ManaRiderEffectSpec
import qualified Parun.Codec.ManaRiderSpec
import qualified Parun.Codec.ManaScaleSpec
import qualified Parun.Codec.ManaSpec
import qualified Parun.Codec.ManaSpecificationSpec
import qualified Parun.Codec.ManaSpendingSpec
import qualified Parun.Codec.ManaSpentSpec
import qualified Parun.Codec.ManaSubstituteSpec
import qualified Parun.Codec.ManaSymbolKindSpec
import qualified Parun.Codec.ManaSymbolSpec
import qualified Parun.Codec.ManaTypeSpec
import qualified Parun.Codec.ManaUnitSpec
import qualified Parun.Codec.ManaValueIsSpec
import qualified Parun.Codec.ManaValuePaymentSpec
import qualified Parun.Codec.ManifestedDreadSpec
import qualified Parun.Codec.MarkTrackerSpec
import qualified Parun.Codec.MeasureSpec
import qualified Parun.Codec.MeasuresSpec
import qualified Parun.Codec.MeldSpec
import qualified Parun.Codec.MentoredSpec
import qualified Parun.Codec.MillSpec
import qualified Parun.Codec.MillTallySpec
import qualified Parun.Codec.MillTriggerSpec
import qualified Parun.Codec.MilledSpec
import qualified Parun.Codec.ModalSpec
import qualified Parun.Codec.ModeIndexSpec
import qualified Parun.Codec.ModeListingSpec
import qualified Parun.Codec.ModeMemorySpec
import qualified Parun.Codec.ModeSelectionSpec
import qualified Parun.Codec.ModeSpec
import qualified Parun.Codec.ModificationSpec
import qualified Parun.Codec.ModifiedRollSpec
import qualified Parun.Codec.ModifyPowerToughnessSpec
import qualified Parun.Codec.ModifyTargetSpec
import qualified Parun.Codec.MonarchTargetSpec
import qualified Parun.Codec.MorphSpec
import qualified Parun.Codec.MorphVariantSpec
import qualified Parun.Codec.MoveCardsFromGraveyardSpec
import qualified Parun.Codec.MoveCardsFromHandSpec
import qualified Parun.Codec.MoveCountersSpec
import qualified Parun.Codec.MoveDurationSpec
import qualified Parun.Codec.MoveManaSpec
import qualified Parun.Codec.MoveSpec
import qualified Parun.Codec.MoveToZoneSpec
import qualified Parun.Codec.MovedBetweenSpec
import qualified Parun.Codec.MovedKindsSpec
import qualified Parun.Codec.MovedSpec
import qualified Parun.Codec.NameChooserSpec
import qualified Parun.Codec.NamePlaceSpec
import qualified Parun.Codec.NameSourceSpec
import qualified Parun.Codec.NamedCopySourceSpec
import qualified Parun.Codec.NamesAreSpec
import qualified Parun.Codec.NeighborSpec
import qualified Parun.Codec.NewWordSpec
import qualified Parun.Codec.NextDamageOutcomeSpec
import qualified Parun.Codec.NextStepOfSpec
import qualified Parun.Codec.NextWindowOfSpec
import qualified Parun.Codec.NextWindowSpec
import qualified Parun.Codec.NinjutsuSpec
import qualified Parun.Codec.NinjutsuVariantSpec
import qualified Parun.Codec.NoteFoldSpec
import qualified Parun.Codec.NoteKindSpec
import qualified Parun.Codec.NoteListSpec
import qualified Parun.Codec.NotePeriodSpec
import qualified Parun.Codec.NoteReadingSpec
import qualified Parun.Codec.NoteTallySpec
import qualified Parun.Codec.NumberClassSpec
import qualified Parun.Codec.NumberFloorSpec
import qualified Parun.Codec.NumberGuessSpec
import qualified Parun.Codec.ObjectCountSpec
import qualified Parun.Codec.ObjectDamageSpec
import qualified Parun.Codec.ObjectIdSpec
import qualified Parun.Codec.ObjectLinkSpec
import qualified Parun.Codec.ObjectRefSpec
import qualified Parun.Codec.ObjectRestrictionSpec
import qualified Parun.Codec.ObjectSnapshotSpec
import qualified Parun.Codec.ObjectViewSpec
import qualified Parun.Codec.OfferCastSpec
import qualified Parun.Codec.OfferNamedCopySpec
import qualified Parun.Codec.OnePerSpec
import qualified Parun.Codec.OnsetSpec
import qualified Parun.Codec.OperandSpec
import qualified Parun.Codec.OptionListSpec
import qualified Parun.Codec.OptionalCostSpec
import qualified Parun.Codec.OptionalDecisionSpec
import qualified Parun.Codec.OptionalitySpec
import qualified Parun.Codec.OrElseLoopSpec
import qualified Parun.Codec.OrElseSpec
import qualified Parun.Codec.OrTappedSpec
import qualified Parun.Codec.OtherCandidatesSpec
import qualified Parun.Codec.OutsideCardSpec
import qualified Parun.Codec.OutsideDestinationSpec
import qualified Parun.Codec.OutsideOfferSpec
import qualified Parun.Codec.OutsidePickSpec
import qualified Parun.Codec.OwnPriceSpec
import qualified Parun.Codec.OwnedZoneSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.ManaSpentSpec.spec s
  Parun.Codec.ManaSubstituteSpec.spec s
  Parun.Codec.MarkTrackerSpec.spec s
  Parun.Codec.NeighborSpec.spec s
  Parun.Codec.NextStepOfSpec.spec s
  Parun.Codec.NextWindowOfSpec.spec s
  Parun.Codec.NextWindowSpec.spec s
  Parun.Codec.ObjectCountSpec.spec s
  Parun.Codec.ManaInsteadSpec.spec s
  Parun.Codec.ManaScaleSpec.spec s
  Parun.Codec.ManaProducerSpec.spec s
  Parun.Codec.ManaRSpec.spec s
  Parun.Codec.MoveCardsFromGraveyardSpec.spec s
  Parun.Codec.MoveCardsFromHandSpec.spec s
  Parun.Codec.ObjectLinkSpec.spec s
  Parun.Codec.ObjectViewSpec.spec s
  Parun.Codec.MakeForetoldSpec.spec s
  Parun.Codec.ManaAbilityResolvedSpec.spec s
  Parun.Codec.ManaAddedCauseSpec.spec s
  Parun.Codec.ManaAddedSpec.spec s
  Parun.Codec.ManaAdditionSpec.spec s
  Parun.Codec.ManaAmongSpec.spec s
  Parun.Codec.ManaCostOfSpec.spec s
  Parun.Codec.ManaCostSourceSpec.spec s
  Parun.Codec.ManaCostSpec.spec s
  Parun.Codec.ManaCountSpec.spec s
  Parun.Codec.ManaFilterSpec.spec s
  Parun.Codec.ManaProductionSpec.spec s
  Parun.Codec.ManaRestrictionSpec.spec s
  Parun.Codec.ManaRetentionSpec.spec s
  Parun.Codec.ManaRiderEffectSpec.spec s
  Parun.Codec.ManaRiderSpec.spec s
  Parun.Codec.ManaSpec.spec s
  Parun.Codec.ManaSpecificationSpec.spec s
  Parun.Codec.ManaSpendingSpec.spec s
  Parun.Codec.ManaSymbolKindSpec.spec s
  Parun.Codec.ManaSymbolSpec.spec s
  Parun.Codec.ManaTypeSpec.spec s
  Parun.Codec.ManaUnitSpec.spec s
  Parun.Codec.ManaValueIsSpec.spec s
  Parun.Codec.ManaValuePaymentSpec.spec s
  Parun.Codec.ManifestedDreadSpec.spec s
  Parun.Codec.MeasureSpec.spec s
  Parun.Codec.MeasuresSpec.spec s
  Parun.Codec.MeldSpec.spec s
  Parun.Codec.MentoredSpec.spec s
  Parun.Codec.MilledSpec.spec s
  Parun.Codec.MillTriggerSpec.spec s
  Parun.Codec.MillSpec.spec s
  Parun.Codec.MillTallySpec.spec s
  Parun.Codec.ModalSpec.spec s
  Parun.Codec.ModeIndexSpec.spec s
  Parun.Codec.ModeSelectionSpec.spec s
  Parun.Codec.ModeSpec.spec s
  Parun.Codec.ModificationSpec.spec s
  Parun.Codec.ModifiedRollSpec.spec s
  Parun.Codec.ModifyPowerToughnessSpec.spec s
  Parun.Codec.ModifyTargetSpec.spec s
  Parun.Codec.MonarchTargetSpec.spec s
  Parun.Codec.MorphSpec.spec s
  Parun.Codec.MorphVariantSpec.spec s
  Parun.Codec.MoveCountersSpec.spec s
  Parun.Codec.MovedBetweenSpec.spec s
  Parun.Codec.MovedKindsSpec.spec s
  Parun.Codec.MovedSpec.spec s
  Parun.Codec.MoveDurationSpec.spec s
  Parun.Codec.MoveManaSpec.spec s
  Parun.Codec.MoveSpec.spec s
  Parun.Codec.MoveToZoneSpec.spec s
  Parun.Codec.NameChooserSpec.spec s
  Parun.Codec.NamePlaceSpec.spec s
  Parun.Codec.NamesAreSpec.spec s
  Parun.Codec.NinjutsuSpec.spec s
  Parun.Codec.NoteFoldSpec.spec s
  Parun.Codec.NinjutsuVariantSpec.spec s
  Parun.Codec.NumberClassSpec.spec s
  Parun.Codec.ObjectIdSpec.spec s
  Parun.Codec.ObjectRefSpec.spec s
  Parun.Codec.ObjectSnapshotSpec.spec s
  Parun.Codec.OfferCastSpec.spec s
  Parun.Codec.OfferNamedCopySpec.spec s
  Parun.Codec.NamedCopySourceSpec.spec s
  Parun.Codec.NumberFloorSpec.spec s
  Parun.Codec.NumberGuessSpec.spec s
  Parun.Codec.OnePerSpec.spec s
  Parun.Codec.OnsetSpec.spec s
  Parun.Codec.OperandSpec.spec s
  Parun.Codec.OptionListSpec.spec s
  Parun.Codec.OtherCandidatesSpec.spec s
  Parun.Codec.OptionalCostSpec.spec s
  Parun.Codec.OptionalDecisionSpec.spec s
  Parun.Codec.OptionalitySpec.spec s
  Parun.Codec.OrElseLoopSpec.spec s
  Parun.Codec.OrElseSpec.spec s
  Parun.Codec.OrTappedSpec.spec s
  Parun.Codec.OutsideCardSpec.spec s
  Parun.Codec.OutsideDestinationSpec.spec s
  Parun.Codec.OutsideOfferSpec.spec s
  Parun.Codec.OutsidePickSpec.spec s
  Parun.Codec.OwnPriceSpec.spec s
  Parun.Codec.OwnedZoneSpec.spec s
  Parun.Codec.ObjectDamageSpec.spec s
  Parun.Codec.NewWordSpec.spec s
  Parun.Codec.NextDamageOutcomeSpec.spec s
  Parun.Codec.ObjectRestrictionSpec.spec s
  Parun.Codec.NoteKindSpec.spec s
  Parun.Codec.NoteListSpec.spec s
  Parun.Codec.NotePeriodSpec.spec s
  Parun.Codec.NoteTallySpec.spec s
  Parun.Codec.NoteReadingSpec.spec s
  Parun.Codec.ModeListingSpec.spec s
  Parun.Codec.ModeMemorySpec.spec s
  Parun.Codec.NameSourceSpec.spec s
