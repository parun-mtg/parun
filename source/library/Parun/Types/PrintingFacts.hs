{-# LANGUAGE Safe #-}

module Parun.Types.PrintingFacts where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.Rarity as Rarity

-- | What a card in a game can ask of a printing beside its set and number
-- (Parun.Types.PrintingIdentity). No characteristic (CR 109.3) and not
-- copiable (CR 707.2).
data PrintingFacts = MkPrintingFacts
  { rarity :: Rarity.Rarity,
    border :: PrintingBorder.PrintingBorder,
    -- | PrintingEntry.watermark.
    watermark :: Maybe Text.Text,
    marks :: Set.Set PrintingMark.PrintingMark,
    -- | The year it was released, its set's unless it has its own; Nothing where the table has neither.
    year :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
