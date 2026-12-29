{-# LANGUAGE Safe #-}

module Parun.Types.Count where

import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Scope as Scope

-- | A number derived from game state: a `scope` to fold over, a `filter` to
-- keep each candidate by, and an `aggregation` that turns the survivors into a
-- number, evaluated by one generic fold (Parun.Engine.Count.evaluate).
--
-- Counts objects or PLAYERS, depending on the Scope (CR 109.1 makes those
-- disjoint). A count over a MANA POOL is Parun.Types.ManaCount.
data Count quantity = MkCount
  { scope :: Scope.Scope Keyword.Keyword,
    filter :: Filter.Filter Keyword.Keyword,
    aggregation :: Aggregation.Aggregation quantity
  }
  deriving (Eq, Ord, Show)
