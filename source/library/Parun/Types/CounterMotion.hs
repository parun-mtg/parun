{-# LANGUAGE Safe #-}

module Parun.Types.CounterMotion where

import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 122: which way a counter trigger's counters moved.
data CounterMotion
  = -- | CR 122.6: put on by a player the relation admits (CR 122.6a's putter).
    Put PlayerRelation.PlayerRelation
  | -- | CR 122.1: removed by a player the relation admits or, for Nothing, however they came off.
    Removed (Maybe PlayerRelation.PlayerRelation)
  | -- | CR 120.3h: removed by a player the relation admits, or by damage from a source they control.
    TakenOff PlayerRelation.PlayerRelation
  deriving (Eq, Ord, Show)
