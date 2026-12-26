{-# LANGUAGE Safe #-}

module Parun.Types.ThrowResult where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.PlanarDieFace as PlanarDieFace

-- | What one thrown coin or die came up: the result an offer to throw it again
-- is put over (Goblin Bookie's "reflip any coin or reroll any die").
data ThrowResult
  = -- | CR 705.1: the face a coin landed on.
    CoinCameUp CoinFace.CoinFace
  | -- | CR 706.2b: the natural result a die came up.
    DieCameUp Natural.Natural
  | -- | CR 901.3a: the face the planar die came up.
    PlanarDieCameUp PlanarDieFace.PlanarDieFace
  deriving (Eq, Ord, Show)
