{-# LANGUAGE Safe #-}

module Parun.Codec.SeatSide where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.SeatSide as SeatSide

codec :: Codec.Codec SeatSide.SeatSide
codec = Arm.enum
