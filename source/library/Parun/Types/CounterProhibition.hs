{-# LANGUAGE Safe #-}

module Parun.Types.CounterProhibition where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.PlayerEffect's CantBeCountered arm (CR 701.6a /
-- 101.2): which spells and abilities can't be countered, and by what.
data CounterProhibition = MkCounterProhibition
  { -- | The victim's own qualities; @And []@ for every spell and ability.
    countered :: Filter.Filter Keyword.Keyword,
    -- | The countering spell's or ability's, matched against it on the stack, never its source.
    counterers :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
