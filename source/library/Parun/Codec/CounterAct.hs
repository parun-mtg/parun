{-# LANGUAGE Safe #-}

module Parun.Codec.CounterAct where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CounterAct as CounterAct

codec :: Codec.Codec CounterAct.CounterAct
codec = Arm.enum
