{-# LANGUAGE Safe #-}

module Parun.Codec.SwapSource where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.SwapSource as SwapSource

codec :: Codec.Codec SwapSource.SwapSource
codec = Arm.enum
