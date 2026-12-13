{-# LANGUAGE Safe #-}

module Parun.Codec.GuessAnswer where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.GuessAnswer as GuessAnswer

codec :: Codec.Codec GuessAnswer.GuessAnswer
codec = Arm.enum
