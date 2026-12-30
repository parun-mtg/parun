{-# LANGUAGE Safe #-}

module Parun.Types.Count where

import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Scope as Scope

-- | A number derived from game state: a `scope` to fold over, a `filter` to
-- keep each candidate by, and an `aggregation` that turns the survivors into a
-- number (Parun.Engine.Count.evaluate). The scope decides whether it counts
-- objects or players (CR 109.1). A count over a mana pool is
-- Parun.Types.ManaCount.
data Count quantity = MkCount
  { scope :: Scope.Scope Keyword.Keyword,
    filter :: Filter.Filter Keyword.Keyword,
    aggregation :: Aggregation.Aggregation quantity
  }
  deriving (Eq, Ord, Show)
