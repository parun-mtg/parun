{-# LANGUAGE Safe #-}

module Parun.Codec.NamePlace where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.NamePlace as NamePlace

codec :: Codec.Codec NamePlace.NamePlace
codec = Arm.enum
