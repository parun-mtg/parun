{-# LANGUAGE Safe #-}

module Parun.Codec.SacrificeExtent where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.SacrificeExtent as SacrificeExtent

codec :: Codec.Codec SacrificeExtent.SacrificeExtent
codec = Arm.enum
