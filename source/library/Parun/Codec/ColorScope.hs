{-# LANGUAGE Safe #-}

module Parun.Codec.ColorScope where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ColorScope as ColorScope

codec :: Codec.Codec ColorScope.ColorScope
codec = Arm.enum
