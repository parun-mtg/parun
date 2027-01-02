{-# LANGUAGE Safe #-}

module Parun.Codec.CombineAs where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CombineAs as CombineAs

codec :: Codec.Codec CombineAs.CombineAs
codec = Arm.enum
