{-# LANGUAGE Safe #-}

module Parun.Types.PrintingTable where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.SetEntry as SetEntry

-- | MTGJSON's printings of the pool's cards, as data/printings.json holds
-- them.
data PrintingTable = MkPrintingTable
  { -- | The day MTGJSON's data was built.
    date :: Text.Text,
    -- | By set code, as MTGJSON writes it (upper case), then by collector number.
    printings :: Map.Map Text.Text (Map.Map Text.Text PrintingEntry.PrintingEntry),
    -- | The sets `printings` names, by the same code; empty in the web client,
    -- whose bundles leave them out (script/bundle-data.js).
    sets :: Map.Map Text.Text SetEntry.SetEntry,
    -- | The artists each credit names, which PrintingEntry.artists points into.
    credits :: Seq.Seq (Set.Set Text.Text)
  }
  deriving (Eq, Show)

-- | A table with no printing, which names none.
empty :: PrintingTable
empty = MkPrintingTable {date = Text.empty, printings = Map.empty, sets = Map.empty, credits = Seq.empty}

-- | The cards with a printing in the set of this code, each by its
-- PrintingEntry.card; none for a code the table lacks.
cardsIn :: Text.Text -> PrintingTable -> Set.Set Text.Text
cardsIn code = foldMap (Set.fromList . fmap PrintingEntry.card . Map.elems) . Map.lookup code . printings
