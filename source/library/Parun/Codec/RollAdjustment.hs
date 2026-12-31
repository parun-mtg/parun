{-# LANGUAGE Safe #-}

module Parun.Codec.RollAdjustment where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RollAdjustment as RollAdjustment

codec :: Codec.Codec RollAdjustment.RollAdjustment
codec = Arm.enum
