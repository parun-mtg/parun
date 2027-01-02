{-# LANGUAGE Safe #-}

module Parun.Types.PrintingTable where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingArt as PrintingArt
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.Rarity as Rarity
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

-- | Every watermark a printing in the table has, each once, in order
-- (docs/decisions/what-a-watermark-is-and-which-may-be-chosen.md).
watermarks :: PrintingTable -> [Text.Text]
watermarks = Set.toAscList . foldMap (Set.fromList . Maybe.mapMaybe PrintingEntry.watermark . Map.elems) . printings

-- | The sets each card has an English printing in, by its PrintingEntry.card.
printedIn :: PrintingTable -> Map.Map Text.Text (Set.Set Text.Text)
printedIn table = Map.fromListWith Set.union $ do
  (code, byNumber) <- Map.toList (printings table)
  entry <- filter inEnglish (Map.elems byNumber)
  pure (PrintingEntry.card entry, Set.singleton code)

-- | Is this printing in English?
inEnglish :: PrintingEntry.PrintingEntry -> Bool
inEnglish = Set.notMember PrintingMark.ForeignLanguage . PrintingEntry.marks

-- | The earliest of these sets, all those of its day, among the kinds a card
-- can be originally printed in
-- (docs/decisions/which-set-a-card-was-originally-printed-in.md).
originallyAmong :: PrintingTable -> Set.Set Text.Text -> Set.Set Text.Text
originallyAmong table codes =
  let counts entry = Foldable.elem (SetEntry.kind entry) (fmap Text.pack ["commander", "core", "draft_innovation", "expansion", "starter"])
      byDay = Map.fromListWith Set.union (fmap (\(code, entry) -> (SetEntry.released entry, Set.singleton code)) (Map.toList (Map.filter counts (releasesAmong table codes))))
   in foldMap fst (Map.minView byDay)

-- | Those of these sets that are releases, each with its entry: the ones the
-- table knows but for those sold only online
-- (docs/decisions/what-a-release-of-a-card-is.md).
releasesAmong :: PrintingTable -> Set.Set Text.Text -> Map.Map Text.Text SetEntry.SetEntry
releasesAmong table = Map.filter (not . SetEntry.digital) . Map.restrictKeys (sets table)

-- | Every value of the quality, by the word a player chooses it by: each
-- watermark or artist in the table by itself, each set's code by its name, and
-- each border and rarity there is, by its word
-- (docs/decisions/what-a-watermark-is-and-which-may-be-chosen.md,
-- docs/decisions/what-an-expansion-symbol-is-and-which-set-may-be-chosen.md,
-- docs/decisions/which-artists-may-be-chosen.md).
choosable :: PrintedQuality.PrintedQuality -> PrintingTable -> Map.Map Text.Text Text.Text
choosable quality table = case quality of
  PrintedQuality.Watermark -> Map.fromSet id (foldMap (Set.fromList . Maybe.mapMaybe PrintingEntry.watermark . Map.elems) (printings table))
  PrintedQuality.Set -> Map.fromList (fmap (\(code, set) -> (SetEntry.name set, code)) (Map.toList (sets table)))
  PrintedQuality.Artist -> Map.fromSet id (Foldable.fold (PrintingArt.credits (art table)))
  PrintedQuality.Border -> Map.fromSet id (Set.fromList (fmap PrintingBorder.word [minBound .. maxBound]))
  PrintedQuality.Rarity -> Map.fromSet id (Set.fromList (fmap Rarity.word [minBound .. maxBound]))
