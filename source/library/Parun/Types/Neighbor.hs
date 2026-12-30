{-# LANGUAGE Safe #-}

module Parun.Types.Neighbor where

import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SeatSide as SeatSide

-- | CR 103.1 / 800.5: the nearest player still in the game on one side of a
-- seat who stands in a relation to the player there.
data Neighbor = MkNeighbor
  { side :: SeatSide.SeatSide,
    relation :: PlayerRelation.PlayerRelation
  }
  deriving (Eq, Ord, Show)
