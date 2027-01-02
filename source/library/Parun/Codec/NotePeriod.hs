{-# LANGUAGE Safe #-}

module Parun.Codec.NotePeriod where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.NotePeriod as NotePeriod

codec :: Codec.Codec NotePeriod.NotePeriod
codec = Arm.enum
