{-# LANGUAGE Safe #-}

module Parun.Codec.CostAnsweredTrigger where

import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostAnsweredTrigger as CostAnsweredTrigger

-- | A bare object keyed by the record's field names, the cost elided where one
-- paid fires it.
codec :: Codec.Codec CostAnsweredTrigger.CostAnsweredTrigger
codec =
  Fields.object $
    CostAnsweredTrigger.MkCostAnsweredTrigger
      <$> Fields.required "payer" PlayerRelation.codec CostAnsweredTrigger.payer
      <*> Fields.required "controller" PlayerRelation.codec CostAnsweredTrigger.controller
      <*> Fields.defaulted "declined" Nothing (Common.maybe ManaCost.codec) CostAnsweredTrigger.declined
