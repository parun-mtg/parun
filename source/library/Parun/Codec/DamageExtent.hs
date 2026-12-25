{-# LANGUAGE Safe #-}

module Parun.Codec.DamageExtent where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DamageExtent as DamageExtent

codec :: Codec.Codec DamageExtent.DamageExtent
codec = Arm.enum
