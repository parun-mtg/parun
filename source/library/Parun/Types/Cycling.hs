{-# LANGUAGE Safe #-}

module Parun.Types.Cycling where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter

-- | CR 702.29a's cycling. searchFor is Nothing for plain cycling and Just for
-- typecycling (CR 702.29e).
data Cycling keyword = MkCycling
  { cost :: Cost.Cost keyword,
    searchFor :: Maybe (Filter.Filter keyword)
  }
  deriving (Eq, Ord, Show)
