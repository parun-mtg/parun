{-# LANGUAGE Safe #-}

module Parun.Types.CounterHolder where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 603.2: whose counters a counter trigger watches.
data CounterHolder
  = -- | The bearer, compared by id (CR 715.2b's "this Saga").
    Self
  | -- | A matching permanent, by last known information (CR 608.2h), or a player so related.
    Permanent (Filter.Filter Keyword.Keyword) (Maybe PlayerRelation.PlayerRelation)
  deriving (Eq, Ord, Show)
