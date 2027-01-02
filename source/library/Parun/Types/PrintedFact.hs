{-# LANGUAGE Safe #-}

module Parun.Types.PrintedFact where

import qualified Data.Text as Text
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.Rarity as Rarity

-- | What Filter.Printed asks of the printing a card is. Not a characteristic
-- (CR 109.3).
data PrintedFact
  = -- | It was printed in the set of this code, as MTGJSON writes it (upper case).
    InSet Text.Text
  | -- | Its card was originally printed in the set of this code (PrintingFacts.originally).
    OriginallyIn Text.Text
  | -- | It was printed at this rarity.
    AtRarity Rarity.Rarity
  | -- | It has this border.
    Bordered PrintingBorder.PrintingBorder
  | -- | It bears this mark.
    Marked PrintingMark.PrintingMark
  | -- | It has this watermark (PrintingEntry.watermark), or any for Nothing.
    Watermarked (Maybe Text.Text)
  | -- | This artist is one of those credited (PrintingFacts.artists).
    ByArtist Text.Text
  | -- | Its card is printed sideways (docs/decisions/which-spells-have-landscape-orientation.md).
    Landscape
  deriving (Eq, Ord, Show)
