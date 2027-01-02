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
    -- | The codes of the sets its card was originally printed in (PrintingTable.originallyAmong).
    originally :: Set.Set Text.Text,
    -- | How many releases its card was printed in (PrintingTable.releasesAmong).
    releases :: Natural.Natural,
    -- | The year it was released, its set's unless it has its own; Nothing where the table has neither.
    year :: Maybe Natural.Natural,
    -- | Each face's artists in printed order, one set where all have the same.
    artists :: [Set.Set Text.Text],
    -- | Each face's illustration likewise, known for a land's alone: one number, one illustration.
    illustrations :: [Natural.Natural]
  }
  deriving (Eq, Ord, Show)
