{-# LANGUAGE Safe #-}

module Parun.Types.CountersInstead where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 614.1a: as many counters as the instruction's count, put on one permanent instead.
data CountersInstead = MkCountersInstead
  { kind :: CounterKind.CounterKind Keyword.Keyword,
    -- | Which permanents the chooser may pick, asked from the replacement's source.
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
