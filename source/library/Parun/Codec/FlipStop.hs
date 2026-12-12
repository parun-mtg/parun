{-# LANGUAGE Safe #-}

module Parun.Codec.FlipStop where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.FlipStop as FlipStop

codec :: Codec.Codec FlipStop.FlipStop
codec = Arm.enum
