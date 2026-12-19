{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.OptionalCost where

import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.OptionalCost as OptionalCost

-- | 'cost' is required; an absent 'limit' is "any number of times".
codec :: Codec.Codec OptionalCost.OptionalCost
codec = Fields.object $ do
  cost <- Fields.required "cost" (Cost.codec Keyword.codec) OptionalCost.cost
  limit <- Fields.defaulted "limit" Nothing (Common.maybe Common.natural) OptionalCost.limit
  pure OptionalCost.MkOptionalCost {OptionalCost.cost = cost, OptionalCost.limit = limit}
