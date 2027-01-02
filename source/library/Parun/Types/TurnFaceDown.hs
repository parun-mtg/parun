{-# LANGUAGE Safe #-}

module Parun.Types.TurnFaceDown where

import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 708.2 / 406.3: which permanents or exiled cards are turned face down, and
-- what the effect lists for the permanents. One listing nothing takes
-- FaceDownCharacteristics.defaultValue (CR 708.2a).
data TurnFaceDown ability = MkTurnFaceDown
  { ref :: ObjectRef.ObjectRef,
    characteristics :: FaceDownCharacteristics.FaceDownCharacteristics ability
  }
  deriving (Eq, Ord, Show)
