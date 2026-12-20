{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRun where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.EntryRun as EntryRun

codec :: Codec.Codec EntryRun.EntryRun
codec = Arm.enum
