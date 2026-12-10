{-# LANGUAGE Safe #-}

module Parun.Codec.CostDestination where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CostDestination as CostDestination

codec :: Codec.Codec CostDestination.CostDestination
codec = Arm.enum
