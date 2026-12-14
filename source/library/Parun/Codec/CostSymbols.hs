{-# LANGUAGE Safe #-}

module Parun.Codec.CostSymbols where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CostSymbols as CostSymbols

-- | Nullary tags.
codec :: Codec.Codec CostSymbols.CostSymbols
codec = Arm.enum
