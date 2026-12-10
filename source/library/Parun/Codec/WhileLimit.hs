{-# LANGUAGE Safe #-}

module Parun.Codec.WhileLimit where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.WhileLimit as WhileLimit

codec :: Codec.Codec WhileLimit.WhileLimit
codec = Arm.enum
