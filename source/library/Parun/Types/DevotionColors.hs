{-# LANGUAGE Safe #-}

module Parun.Types.DevotionColors where

import qualified Data.Set as Set
import qualified Parun.Types.Color as Color

-- | CR 700.5: the colours a devotion counts (Parun.Types.Devotion's `colors`).
data DevotionColors
  = -- | CR 700.5: the colours the card names.
    Listed (Set.Set Color.Color)
  | -- | CR 700.5 / 608.2d: the colours last chosen for the source, none reading 0.
    SourceChosen
  deriving (Eq, Ord, Show)
