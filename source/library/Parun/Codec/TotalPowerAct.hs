{-# LANGUAGE Safe #-}

module Parun.Codec.TotalPowerAct where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.TotalPowerAct as TotalPowerAct

codec :: Codec.Codec TotalPowerAct.TotalPowerAct
codec = Arm.enum
