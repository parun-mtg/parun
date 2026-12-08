{-# LANGUAGE Safe #-}

module Parun.Codec.CoEntering where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CoEntering as CoEntering

codec :: Codec.Codec CoEntering.CoEntering
codec = Arm.enum
