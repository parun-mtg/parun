{-# LANGUAGE Safe #-}

module Parun.Types.TurnFaceDown where

import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.ObjectRef as ObjectRef

-- | The payload of Parun.Types.Effect's TurnFaceDown arm: WHICH permanents are
-- turned face down, and WHAT the effect lists for them (CR 708.2). Backslide
-- lists nothing and takes FaceDownCharacteristics.defaultValue, CR 708.2a's
-- 2\/2; Cyber Conversion lists "a 2\/2 Cyberman artifact creature".
--
-- An ObjectRef and not a bare slot: Ixidron's "all other nontoken creatures"
-- names no slot at all.
data TurnFaceDown ability = MkTurnFaceDown
  { ref :: ObjectRef.ObjectRef,
    characteristics :: FaceDownCharacteristics.FaceDownCharacteristics ability
  }
  deriving (Eq, Ord, Show)
