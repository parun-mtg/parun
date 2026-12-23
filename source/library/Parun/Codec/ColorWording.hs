{-# LANGUAGE Safe #-}

module Parun.Codec.ColorWording where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ColorWording as ColorWording

codec :: Codec.Codec ColorWording.ColorWording
codec = Arm.enum
