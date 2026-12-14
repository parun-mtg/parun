{-# LANGUAGE Safe #-}

module Parun.Codec.ManaProducer where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ManaProducer as ManaProducer

codec :: Codec.Codec ManaProducer.ManaProducer
codec = Arm.enum
