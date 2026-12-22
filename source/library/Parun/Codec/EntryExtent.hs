{-# LANGUAGE Safe #-}

module Parun.Codec.EntryExtent where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.EntryExtent as EntryExtent

codec :: Codec.Codec EntryExtent.EntryExtent
codec = Arm.enum
