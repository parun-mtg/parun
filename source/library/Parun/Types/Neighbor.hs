{-# LANGUAGE Safe #-}

module Parun.Types.Neighbor where

import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SeatSide as SeatSide

-- | CR 103.1 / 800.5: the nearest player still in the game on one side of a
-- seat, or next in turn order for Nothing (CR 101.4), who stands in a relation
-- to the player there.
data Neighbor = MkNeighbor
  { side :: Maybe SeatSide.SeatSide,
    relation :: PlayerRelation.PlayerRelation
  }
  deriving (Eq, Ord, Show)
