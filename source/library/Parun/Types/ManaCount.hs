{-# LANGUAGE Safe #-}

module Parun.Types.ManaCount where

import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.PlayerRef as PlayerRef

-- | A number derived from a mana pool: whose pool to look in, and which of the
-- units in it to keep (Omnath, Locus of Mana).
--
-- Not a Parun.Types.Count scope: the pool is not one of CR 400.1's zones (CR
-- 106.4 attaches it to a player), and neither Filter nor Aggregation fits a
-- mana unit.
--
-- Read LIVE, per projection, never stored or sampled: a mana ability resolves
-- without the stack (CR 605.3a/605.3b), so the pool changes with no state-based
-- action and no priority pass in between.
data ManaCount = MkManaCount
  { player :: PlayerRef.PlayerRef,
    filter :: ManaFilter.ManaFilter
  }
  deriving (Eq, Ord, Show)
