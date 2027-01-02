{-# LANGUAGE Safe #-}

module Parun.Codec.CommanderChange where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CommanderChange as CommanderChange

codec :: Codec.Codec CommanderChange.CommanderChange
codec = Arm.enum
