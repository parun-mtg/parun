{-# LANGUAGE Safe #-}

module Parun.Codec.AggregationSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Aggregation as Aggregation
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Trait as Trait

-- Instantiated at Integer, the simplest element codec available: Aggregation is
-- parametric in the per-member quantity it reads, and no card cares which
-- concrete element type this spec exercises.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Aggregation" $ do
  Spec.it s "Members" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      Aggregation.Members
      " {\"type\":\"Members\"} "
  Spec.it s "Distinct" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      (Aggregation.Distinct DistinctOf.CardTypes)
      " {\"type\":\"Distinct\",\"value\":\"CardTypes\"} "
  Spec.it s "MostSharing" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      (Aggregation.MostSharing Trait.Color)
      " {\"type\":\"MostSharing\",\"value\":{\"type\":\"Color\"}} "
  Spec.it s "DistinctNames" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      Aggregation.DistinctNames
      " {\"type\":\"DistinctNames\"} "
  Spec.it s "OneOfEach" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      (Aggregation.OneOfEach (Set.fromList [Subtype.Listed ListedSubtype.Crab, Subtype.Listed ListedSubtype.Whale]))
      " {\"type\":\"OneOfEach\",\"value\":[\"Crab\",\"Whale\"]} "
  Spec.it s "Greatest" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      (Aggregation.Greatest 3)
      " {\"type\":\"Greatest\",\"value\":3} "
  Spec.it s "LongestRun" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      (Aggregation.LongestRun 3)
      " {\"type\":\"LongestRun\",\"value\":3} "
  Spec.it s "Total" $
    CommonSpec.assertCodec
      s
      (Aggregation.codec Common.integer)
      (Aggregation.Total 3)
      " {\"type\":\"Total\",\"value\":3} "
