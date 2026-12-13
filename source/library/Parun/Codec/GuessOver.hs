{-# LANGUAGE Safe #-}

module Parun.Codec.GuessOver where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.GuessOver as GuessOver

-- | Nullary tags, Parun.Codec.AbilityKind's shape.
codec :: Codec.Codec GuessOver.GuessOver
codec = Arm.enum
