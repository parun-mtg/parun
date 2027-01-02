{-# LANGUAGE Safe #-}

module Parun.Types.AlsoCommander where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | Which cards can be a deck's other commander beside the card saying so.
--
-- docs/decisions/which-cards-a-tomik-card-means.md.
data AlsoCommander = MkAlsoCommander
  { -- | CR 109.3: asked of the card as printed.
    matching :: Filter.Filter Keyword.Keyword,
    -- | CR 903.4: the most colours its identity may have, which no Filter reads; Nothing for any.
    maximumIdentity :: Maybe Natural.Natural,
    -- | CR 205.4: whether it is made legendary, and then as CR 903.3 asks: "promoted to legendary".
    becomesLegendary :: Bool
  }
  deriving (Eq, Ord, Show)
