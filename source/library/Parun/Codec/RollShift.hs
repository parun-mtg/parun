{-# LANGUAGE Safe #-}

module Parun.Codec.RollShift where

import qualified Parun.Codec.RollAdjustment as RollAdjustment
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.RollShift as RollShift

codec :: Codec.Codec RollShift.RollShift
codec =
  Fields.object $
    RollShift.MkRollShift
      <$> Fields.required "amount" Common.natural RollShift.amount
      <*> Fields.defaulted "ways" RollShift.eitherWay (Common.nonEmpty RollAdjustment.codec) RollShift.ways
      <*> Fields.defaulted "mandatory" False Common.boolean RollShift.mandatory
