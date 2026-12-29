{-# LANGUAGE Safe #-}

module Parun.Types.Emerge where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's Emerge arm. quality is Nothing for CR
-- 702.119a, whose victim is a creature, and Just for CR 702.119b, whose victim
-- is a [quality] PERMANENT; that changes only the pool the sacrifice is drawn
-- from.
--
-- PARAMETRIC in the keyword: the fields name a Cost and a Filter, both of which
-- can name a Keyword, and Keyword names THIS. Only @Emerge Keyword.Keyword@ is
-- ever written.
data Emerge keyword = MkEmerge
  { cost :: Cost.Cost keyword,
    quality :: Maybe (Filter.Filter keyword)
  }
  deriving (Eq, Ord, Show)
