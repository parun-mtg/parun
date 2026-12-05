{-# LANGUAGE Safe #-}

module Parun.Codec.CausedAct where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CausedAct as CausedAct

codec :: Codec.Codec CausedAct.CausedAct
codec = Arm.enum
