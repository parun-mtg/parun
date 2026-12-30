{-# LANGUAGE Safe #-}

module Parun.Types.WithCounters where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 614.1c: which counters the permanent enters with, and how many of each.
--
-- A map by kind: one row per kind would make each its own candidate in
-- CR 616.1's pool, where CR 614.5 gives a scaling replacement one opportunity
-- across the whole entry.
newtype WithCounters = MkWithCounters
  { counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity
  }
  deriving (Eq, Ord, Show)

-- | The row of one kind of counter.
one :: CounterKind.CounterKind Keyword.Keyword -> Quantity.Quantity -> WithCounters
one kind amount = MkWithCounters (Map.singleton kind amount)
