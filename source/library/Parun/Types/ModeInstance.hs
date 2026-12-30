{-# LANGUAGE Safe #-}

module Parun.Types.ModeInstance where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ModeIndex as ModeIndex

-- | CR 700.2d: one instance of a chosen mode: which mode, and which occurrence
-- of it among the ones chosen (0-based).
--
-- Ord, and so the field order, is resolution order: the spell's own text before
-- every card spliced onto it (CR 702.47b), and within one text ModeIndex order
-- (CR 608.2c).
data ModeInstance = MkModeInstance
  { -- | CR 702.47b: 0 for the spell's own text, k for the k-th card spliced onto it.
    splice :: Natural.Natural,
    index :: ModeIndex.ModeIndex,
    occurrence :: Natural.Natural,
    -- | CR 608.2c: runs Parun.Types.Modal's `shared` clauses, `index` being one past the last mode.
    shared :: Bool
  }
  deriving (Eq, Ord, Show)
