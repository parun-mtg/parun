{-# LANGUAGE Safe #-}

module Parun.Types.BlockRoads where

-- | Which of Parun.Types.BlockProducer's roads a look back at a block counts.
data BlockRoads
  = -- | CR 509.3d: every road, a creature put onto the battlefield blocking included.
    AnyRoad
  | -- | CR 509.4: every road but that one, whose creature never "blocked".
    ExceptEntering
  deriving (Eq, Ord, Show)
