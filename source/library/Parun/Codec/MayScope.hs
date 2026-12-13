{-# LANGUAGE Safe #-}

module Parun.Codec.MayScope where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.MayScope as MayScope

codec :: Codec.Codec MayScope.MayScope
codec = Arm.enum
