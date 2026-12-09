{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.BlightCost where

import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BlightCost as BlightCost

codec :: Codec.Codec BlightCost.BlightCost
codec = Fields.object $ do
  amount <- Fields.required "amount" CostAmount.codec BlightCost.amount
  keywordAction <- Fields.defaulted "keywordAction" True Common.boolean BlightCost.keywordAction
  pure BlightCost.MkBlightCost {BlightCost.amount = amount, BlightCost.keywordAction = keywordAction}
