{-# LANGUAGE Safe #-}

module Parun.Codec.Removal where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Removal as Removal

codec :: Codec.Codec Removal.Removal
codec = Arm.enum
