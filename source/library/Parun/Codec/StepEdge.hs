{-# LANGUAGE Safe #-}

module Parun.Codec.StepEdge where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.StepEdge as StepEdge

codec :: Codec.Codec StepEdge.StepEdge
codec = Arm.enum
