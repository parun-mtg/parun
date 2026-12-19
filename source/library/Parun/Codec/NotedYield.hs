{-# LANGUAGE Safe #-}

module Parun.Codec.NotedYield where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.NotedYield as NotedYield

-- | Nullary tags, Parun.Codec.AbilityKind's shape and for its reason.
codec :: Codec.Codec NotedYield.NotedYield
codec = Arm.enum
