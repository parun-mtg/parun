{-# LANGUAGE Safe #-}

module Parun.Codec.TargetStance where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.TargetStance as TargetStance

codec :: Codec.Codec TargetStance.TargetStance
codec = Arm.enum
