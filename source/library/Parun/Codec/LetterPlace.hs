{-# LANGUAGE Safe #-}

module Parun.Codec.LetterPlace where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.LetterPlace as LetterPlace

codec :: Codec.Codec LetterPlace.LetterPlace
codec = Arm.enum
