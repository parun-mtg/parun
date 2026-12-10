{-# LANGUAGE Safe #-}

module Parun.Codec.IllegalTarget where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.IllegalTarget as IllegalTarget

codec :: Codec.Codec IllegalTarget.IllegalTarget
codec = Arm.enum
