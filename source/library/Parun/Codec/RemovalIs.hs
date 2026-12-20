{-# LANGUAGE Safe #-}

module Parun.Codec.RemovalIs where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RemovalIs as RemovalIs

codec :: Codec.Codec RemovalIs.RemovalIs
codec = Arm.enum
