{-# LANGUAGE Safe #-}

module Parun.Codec.TapCause where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.TapCause as TapCause

codec :: Codec.Codec TapCause.TapCause
codec = Arm.enum
