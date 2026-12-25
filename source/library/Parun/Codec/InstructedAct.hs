{-# LANGUAGE Safe #-}

module Parun.Codec.InstructedAct where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.InstructedAct as InstructedAct

codec :: Codec.Codec InstructedAct.InstructedAct
codec = Arm.enum
