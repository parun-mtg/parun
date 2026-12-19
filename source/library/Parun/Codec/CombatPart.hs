{-# LANGUAGE Safe #-}

module Parun.Codec.CombatPart where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CombatPart as CombatPart

codec :: Codec.Codec CombatPart.CombatPart
codec = Arm.enum
