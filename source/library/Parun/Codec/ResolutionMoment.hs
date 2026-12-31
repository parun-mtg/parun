{-# LANGUAGE Safe #-}

module Parun.Codec.ResolutionMoment where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ResolutionMoment as ResolutionMoment

-- | Nullary tags, Parun.Codec.AbilityKind's shape and for its reason.
codec :: Codec.Codec ResolutionMoment.ResolutionMoment
codec = Arm.enum
