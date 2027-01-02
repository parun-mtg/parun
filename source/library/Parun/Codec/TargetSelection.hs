{-# LANGUAGE Safe #-}

module Parun.Codec.TargetSelection where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.TargetSelection as TargetSelection

codec :: Codec.Codec TargetSelection.TargetSelection
codec = Arm.enum
