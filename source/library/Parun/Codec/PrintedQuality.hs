{-# LANGUAGE Safe #-}

module Parun.Codec.PrintedQuality where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PrintedQuality as PrintedQuality

codec :: Codec.Codec PrintedQuality.PrintedQuality
codec = Arm.enum
