{-# LANGUAGE Safe #-}

module Parun.Codec.Sight where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Sight as Sight

codec :: Codec.Codec Sight.Sight
codec = Arm.enum
