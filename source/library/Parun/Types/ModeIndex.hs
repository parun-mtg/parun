{-# LANGUAGE Safe #-}

module Parun.Types.ModeIndex where

import qualified Numeric.Natural as Natural

-- | CR 700.2: a mode, referenced by its ORDINAL in the printed list. Ord is
-- load-bearing: the chosen modes are kept SORTED by it (a Seq, since CR
-- 700.2d lets one index appear twice), and its ordering IS printed order, in
-- which CR 608.2c resolves modes.
newtype ModeIndex = MkModeIndex
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
