{-# LANGUAGE Safe #-}

module Parun.Codec.BlightCost where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ChosenCounters as ChosenCounters
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BlightCost as BlightCost

-- | @plain@ is omitted for the keyword action. The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (BlightCost.BlightCost keyword)
codec keywordCodec =
  Fields.object $
    BlightCost.MkBlightCost
      <$> Fields.required "amount" CostAmount.codec BlightCost.amount
      <*> Fields.defaulted "plain" Nothing (Common.maybe (ChosenCounters.codec keywordCodec)) BlightCost.plain
