{-# LANGUAGE Safe #-}

module Parun.Codec.ModeListing where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ModeListing as ModeListing

codec :: Codec.Codec ModeListing.ModeListing
codec = Arm.enum
