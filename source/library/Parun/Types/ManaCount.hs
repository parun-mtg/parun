{-# LANGUAGE Safe #-}

module Parun.Types.ManaCount where

import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.PlayerRef as PlayerRef

-- | How many units of a player's mana pool (CR 106.4) the filter keeps.
--
-- Read live per projection, never stored: a mana ability changes the pool with
-- no state-based action or priority pass between (CR 605.3a/605.3b).
data ManaCount = MkManaCount
  { player :: PlayerRef.PlayerRef,
    filter :: ManaFilter.ManaFilter
  }
  deriving (Eq, Ord, Show)
