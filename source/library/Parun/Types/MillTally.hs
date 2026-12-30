{-# LANGUAGE Safe #-}

module Parun.Types.MillTally where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | What a mill (CR 701.17) records for a later effect of the same resolution:
-- `slot` is where the number goes, and `filter` which of the milled cards
-- count.
--
-- Every milled card is asked, wherever a replacement sent it
-- (docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md). A card
-- counting those "put into a graveyard this way" (CR 614.6) counts the mill's
-- own slot in the graveyard instead.
data MillTally = MkMillTally
  { slot :: SlotName.SlotName,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
