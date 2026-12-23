{-# LANGUAGE Safe #-}

module Parun.Codec.LifeStart where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.LifeStart as LifeStart

codec :: Codec.Codec LifeStart.LifeStart
codec = Arm.enum
