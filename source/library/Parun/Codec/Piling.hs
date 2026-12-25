{-# LANGUAGE Safe #-}

module Parun.Codec.Piling where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Piling as Piling

codec :: Codec.Codec Piling.Piling
codec = Arm.enum
