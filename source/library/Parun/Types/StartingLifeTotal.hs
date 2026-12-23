{-# LANGUAGE Safe #-}

module Parun.Types.StartingLifeTotal where

import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 103.4 / 119.1: a player's life total as the game or the turn began.
data StartingLifeTotal = MkStartingLifeTotal
  { player :: PlayerRef.PlayerRef,
    start :: LifeStart.LifeStart
  }
  deriving (Eq, Ord, Show)
