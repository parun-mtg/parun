{-# LANGUAGE Safe #-}

module Parun.Codec.HeldShare where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.HeldShare as HeldShare

codec :: Codec.Codec HeldShare.HeldShare
codec = Arm.enum
