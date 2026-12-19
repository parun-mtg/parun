{-# LANGUAGE Safe #-}

module Parun.Codec.LethalDamage where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.LethalDamage as LethalDamage

codec :: Codec.Codec LethalDamage.LethalDamage
codec = Arm.enum
