{-# LANGUAGE Safe #-}

module Parun.Codec.Layer where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Layer as Layer

codec :: Codec.Codec Layer.Layer
codec = Arm.enum
