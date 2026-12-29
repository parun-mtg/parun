{-# LANGUAGE Safe #-}

module Parun.Types.Cycling where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's Cycling arm (CR 702.29a). searchFor is
-- Nothing for plain cycling and Just for typecycling (CR 702.29e).
--
-- PARAMETRIC in the keyword to avoid a module cycle: the fields name a Cost and
-- a Filter, both of which can name a Keyword, and Keyword names THIS.
data Cycling keyword = MkCycling
  { cost :: Cost.Cost keyword,
    searchFor :: Maybe (Filter.Filter keyword)
  }
  deriving (Eq, Ord, Show)
