{-# LANGUAGE Safe #-}

module Parun.Codec.CopiedFrom where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CopiedFrom as CopiedFrom

codec :: Codec.Codec CopiedFrom.CopiedFrom
codec = Arm.enum
