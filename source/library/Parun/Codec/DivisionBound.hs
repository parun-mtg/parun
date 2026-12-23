{-# LANGUAGE Safe #-}

module Parun.Codec.DivisionBound where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DivisionBound as DivisionBound

codec :: Codec.Codec DivisionBound.DivisionBound
codec = Arm.enum
