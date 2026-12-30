{-# LANGUAGE Safe #-}

module Parun.Types.SearchPortion where

import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The cards of a library one search instruction looks through in place of
-- the whole (CR 701.23a), still a search of that library:
-- docs/decisions/whether-a-search-printed-over-a-portion-of-a-library-searches-that-library.md.
data SearchPortion
  = -- | CR 701.23a: the library's top that many cards.
    Top Quantity.Quantity
  | -- | The library cards the slot names, as a pile of it is (CR 700.3c).
    Among SlotName.SlotName
  deriving (Eq, Ord, Show)
