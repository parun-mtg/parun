{-# LANGUAGE Safe #-}

module Parun.Codec.RiderObligation where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RiderObligation as RiderObligation

codec :: Codec.Codec RiderObligation.RiderObligation
codec = Arm.enum
