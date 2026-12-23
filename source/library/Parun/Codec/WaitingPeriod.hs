{-# LANGUAGE Safe #-}

module Parun.Codec.WaitingPeriod where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.WaitingPeriod as WaitingPeriod

codec :: Codec.Codec WaitingPeriod.WaitingPeriod
codec = Arm.enum
