{-# LANGUAGE Safe #-}

module Parun.Types.PrintingEntry where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.Rarity as Rarity

-- | What one set code and collector number print, as data/printings.json
-- holds it.
data PrintingEntry = MkPrintingEntry
  { -- | Its card's Parun.Engine.Card.cardKey.
    card :: Text.Text,
    rarity :: Rarity.Rarity,
    -- | CR 718.1: the numbers it lights, empty for every card but an Attraction.
    lights :: Set.Set Natural.Natural,
    border :: PrintingBorder.PrintingBorder,
    -- | MTGJSON's name for its watermark, "mirran"; Nothing for none.
    watermark :: Maybe Text.Text,
    marks :: Set.Set PrintingMark.PrintingMark,
    -- | The year it was released, where that isn't its set's (SetEntry.released).
    year :: Maybe Natural.Natural,
    -- | The credit on each face in printed order, by its place in
    -- PrintingTable.credits: one where all have the same, none where one has none.
    artists :: [Natural.Natural],
    -- | Each face's illustration, likewise, each a number another printing of the
    -- same one has; empty but where a land has it.
    illustrations :: [Natural.Natural]
  }
  deriving (Eq, Show)

-- | A printing with nothing to say but its card and rarity.
plain :: Text.Text -> Rarity.Rarity -> PrintingEntry
plain c r = MkPrintingEntry {card = c, rarity = r, lights = Set.empty, border = PrintingBorder.MkBlack, watermark = Nothing, marks = Set.empty, year = Nothing, artists = [], illustrations = []}
