{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCountersRemoved where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 122.1: how many counters of one kind a player lost, CR 107.14's payment
-- of {E} included. The amount rather than Parun.Types.PlayerCountersPlaced's
-- pair: nothing asks a player's count on either side of a loss.
data PlayerCountersRemoved = MkPlayerCountersRemoved
  { player :: PlayerId.PlayerId,
    kind :: PlayerCounterKind.PlayerCounterKind,
    amount :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
