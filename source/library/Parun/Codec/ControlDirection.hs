{-# LANGUAGE Safe #-}

module Parun.Codec.ControlDirection where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ControlDirection as ControlDirection

codec :: Codec.Codec ControlDirection.ControlDirection
codec = Arm.enum
