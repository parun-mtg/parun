{-# LANGUAGE Safe #-}

module Parun.Types.Boon where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerRef as PlayerRef

-- | An Alchemy boon: a triggered ability a player gets, spent by triggering.
data Boon = MkBoon
  { -- | The player who gets it, and controls it in place of CR 603.7d-e's.
    player :: PlayerRef.PlayerRef,
    -- | How many times it triggers: 1 is "a one-time boon".
    uses :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
