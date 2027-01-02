{-# LANGUAGE Safe #-}

module Parun.Codec.PlayedAs where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PlayedAs as PlayedAs

codec :: Codec.Codec PlayedAs.PlayedAs
codec = Arm.enum
