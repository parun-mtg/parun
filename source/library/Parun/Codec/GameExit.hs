{-# LANGUAGE Safe #-}

module Parun.Codec.GameExit where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.GameExit as GameExit

codec :: Codec.Codec GameExit.GameExit
codec = Arm.enum
