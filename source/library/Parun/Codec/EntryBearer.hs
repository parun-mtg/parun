{-# LANGUAGE Safe #-}

module Parun.Codec.EntryBearer where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.EntryBearer as EntryBearer

codec :: Codec.Codec EntryBearer.EntryBearer
codec = Arm.enum
