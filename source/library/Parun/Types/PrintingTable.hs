{-# LANGUAGE Safe #-}

module Parun.Types.PrintingTable where

import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingArt as PrintingArt
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.SetEntry as SetEntry

-- | MTGJSON's printings of the pool's cards, as data/printings.json holds
-- them.
data PrintingTable = MkPrintingTable
  { -- | The day MTGJSON's data was built.
    date :: Text.Text,
    -- | By set code, as MTGJSON writes it (upper case), then by collector number.
    printings :: Map.Map Text.Text (Map.Map Text.Text PrintingEntry.PrintingEntry),
    -- | The sets `printings` names, by the same code.
    sets :: Map.Map Text.Text SetEntry.SetEntry,
    -- | Who drew them, from a file of its own, data/printing-art.json.
    art :: PrintingArt.PrintingArt
  }
  deriving (Eq, Show)

-- | A table with no printing, which names none.
empty :: PrintingTable
empty = MkPrintingTable {date = Text.empty, printings = Map.empty, sets = Map.empty, art = PrintingArt.empty}

-- | The cards with a printing in the set of this code, each by its
-- PrintingEntry.card; none for a code the table lacks.
cardsIn :: Text.Text -> PrintingTable -> Set.Set Text.Text
cardsIn code = foldMap (Set.fromList . fmap PrintingEntry.card . Map.elems) . Map.lookup code . printings

-- | Every value of the quality in the table, by the word a player chooses it by:
-- a watermark by itself, and a set's code by its name
-- (docs/decisions/what-a-watermark-is-and-which-may-be-chosen.md,
-- docs/decisions/what-an-expansion-symbol-is-and-which-set-may-be-chosen.md).
choosable :: PrintedQuality.PrintedQuality -> PrintingTable -> Map.Map Text.Text Text.Text
choosable quality table = case quality of
  PrintedQuality.Watermark -> Map.fromSet id (foldMap (Set.fromList . Maybe.mapMaybe PrintingEntry.watermark . Map.elems) (printings table))
  PrintedQuality.Set -> Map.fromList (fmap (\(code, set) -> (SetEntry.name set, code)) (Map.toList (sets table)))
