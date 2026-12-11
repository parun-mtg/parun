{-# LANGUAGE Safe #-}

module Parun.Codec.ManaValuePayment where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ManaValuePayment as ManaValuePayment

codec :: Codec.Codec ManaValuePayment.ManaValuePayment
codec = Arm.enum
