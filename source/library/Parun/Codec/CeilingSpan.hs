{-# LANGUAGE Safe #-}

module Parun.Codec.CeilingSpan where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CeilingSpan as CeilingSpan

codec :: Codec.Codec CeilingSpan.CeilingSpan
codec = Arm.enum
