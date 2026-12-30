{-# LANGUAGE Safe #-}

module Parun.Types.MoveThisFrom where

import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Zone as Zone

-- | The zone the object the cost is on leaves, and where it goes.
data MoveThisFrom = MkMoveThisFrom
  { -- | CR 113.6m: its owner's graveyard or hand, where the ability functions, or the battlefield.
    zone :: Zone.Zone,
    -- | CR 406.2: exile; CR 400.3: the bottom of its owner's library.
    destination :: CostDestination.CostDestination
  }
  deriving (Eq, Ord, Show)
