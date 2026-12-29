{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCounterTally where

import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Quantity's PlayerCounters arm: how many counters
-- of that kind, or of every kind summed for Nothing, a player has (CR 122.1).
--
-- NOT Parun.Types.PlayerCounters, despite the arm's tag: that record's quantity
-- is how many counters to move, and this one asks how many are already there.
data PlayerCounterTally = MkPlayerCounterTally
  { player :: PlayerRef.PlayerRef,
    kind :: Maybe PlayerCounterKind.PlayerCounterKind
  }
  deriving (Eq, Ord, Show)
