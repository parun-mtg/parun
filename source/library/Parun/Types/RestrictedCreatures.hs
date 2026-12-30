{-# LANGUAGE Safe #-}

module Parun.Types.RestrictedCreatures where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | Which objects a resolution-generated rules-modifying effect covers, by
-- CR 611.2c's two readings: the objects it named when it began, and a class it
-- re-reads thereafter. Not only creatures: Exhaustion's prohibition reaches
-- lands too.
data RestrictedCreatures named
  = -- | The permanents a ref names, read once; one that leaves and returns isn't one (CR 400.7).
    Named named
  | -- | CR 611.2c: every object matching, re-read whenever asked, later arrivals included.
    Matching (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)
