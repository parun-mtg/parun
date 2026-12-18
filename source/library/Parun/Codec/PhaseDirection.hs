{-# LANGUAGE Safe #-}

module Parun.Codec.PhaseDirection where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PhaseDirection as PhaseDirection

codec :: Codec.Codec PhaseDirection.PhaseDirection
codec = Arm.enum
