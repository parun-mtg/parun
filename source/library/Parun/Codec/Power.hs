{-# LANGUAGE Safe #-}

module Parun.Codec.Power where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.Power as Power

codec :: Codec.Codec Power.Power
codec = Common.wrapper Quantity.codec Power.MkPower Power.unwrap
