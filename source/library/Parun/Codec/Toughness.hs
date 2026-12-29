{-# LANGUAGE Safe #-}

module Parun.Codec.Toughness where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.Toughness as Toughness

codec :: Codec.Codec Toughness.Toughness
codec = Common.wrapper Quantity.codec Toughness.MkToughness Toughness.unwrap
