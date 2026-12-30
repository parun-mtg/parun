{-# LANGUAGE Safe #-}

module Parun.Types.Backup where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural

-- | The payload of Parun.Types.Keyword's Backup arm: CR 702.165a's N, and the
-- keywords the card prints ABOVE this backup line, which that rule keeps out of
-- the grant. It rides the keyword, so a copy keeps it (CR 702.165b).
--
-- Parametric in the keyword because Keyword names this.
data Backup keyword = MkBackup
  { count :: Natural.Natural,
    printedAbove :: Set.Set keyword
  }
  deriving (Eq, Ord, Show)
