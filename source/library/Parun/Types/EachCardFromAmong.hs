{-# LANGUAGE Safe #-}

module Parun.Types.EachCardFromAmong where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | "All land cards revealed this way": every member the Filter matches of a
-- group an earlier effect of this resolution, or the triggering event, bound.
-- Nobody is asked. Matched against the CR 613 projection when the instruction
-- is reached (CR 608.2c).
data EachCardFromAmong = MkEachCardFromAmong
  { slot :: SlotName.SlotName,
    filter :: Filter.Filter Keyword.Keyword,
    -- | Only the first member the filter admits, in the order the group was bound.
    first :: Bool
  }
  deriving (Eq, Ord, Show)
