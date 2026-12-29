{-# LANGUAGE Safe #-}

module Parun.Types.EachCardFromAmong where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | The printed words "all land cards revealed this way": EVERY member of a
-- group an earlier effect of this resolution, or the triggering event, bound
-- that the Filter matches (Mulch). Nobody is ASKED, unlike
-- Parun.Types.ChosenCardFromAmong. Matched against the CR 613 projection when
-- the instruction is reached (CR 608.2c).
--
-- "The rest" needs no arm: a LATER clause reading the same slot with
-- Parun.Types.ObjectRef.InSlot finds the matched cards gone, CR 400.7 having
-- minted new objects for them.
data EachCardFromAmong = MkEachCardFromAmong
  { slot :: SlotName.SlotName,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
