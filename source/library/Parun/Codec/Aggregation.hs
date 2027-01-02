{-# LANGUAGE Safe #-}

module Parun.Codec.Aggregation where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DistinctOf as DistinctOf
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.Aggregation as Aggregation

-- | Parametric in the per-member quantity Greatest reads, which keeps this
-- module below Parun.Codec.Quantity rather than in a cycle with it.
codec :: (Typeable.Typeable q, Eq q) => Codec.Codec q -> Codec.Codec (Aggregation.Aggregation q)
codec quantityCodec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Members" Aggregation.Members,
      Arm.payload "Distinct" DistinctOf.codec Aggregation.Distinct (\x -> case x of Aggregation.Distinct y -> Just y; _ -> Nothing),
      Arm.payload "MostSharing" Trait.codec Aggregation.MostSharing (\x -> case x of Aggregation.MostSharing y -> Just y; _ -> Nothing),
      Arm.nullary "DistinctNames" Aggregation.DistinctNames,
      Arm.payload "OneOfEach" (Common.set Subtype.codec) Aggregation.OneOfEach (\x -> case x of Aggregation.OneOfEach y -> Just y; _ -> Nothing),
      Arm.payload "Greatest" quantityCodec Aggregation.Greatest (\x -> case x of Aggregation.Greatest y -> Just y; _ -> Nothing),
      Arm.payload "LongestRun" quantityCodec Aggregation.LongestRun (\x -> case x of Aggregation.LongestRun y -> Just y; _ -> Nothing),
      Arm.payload "Total" quantityCodec Aggregation.Total (\x -> case x of Aggregation.Total y -> Just y; _ -> Nothing)
    ]

tagOf :: Aggregation.Aggregation q -> String
tagOf x = case x of
  Aggregation.Members {} -> "Members"
  Aggregation.Distinct {} -> "Distinct"
  Aggregation.MostSharing {} -> "MostSharing"
  Aggregation.DistinctNames {} -> "DistinctNames"
  Aggregation.OneOfEach {} -> "OneOfEach"
  Aggregation.Greatest {} -> "Greatest"
  Aggregation.LongestRun {} -> "LongestRun"
  Aggregation.Total {} -> "Total"
