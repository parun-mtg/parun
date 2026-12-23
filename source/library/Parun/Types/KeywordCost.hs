{-# LANGUAGE Safe #-}

module Parun.Types.KeywordCost where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.ManaCost as ManaCost

-- | A keyword ability's [cost] for a cast made later, from the payload of
-- Parun.Types.Keyword's Foretell, Madness and Miracle arms: either stated, or
-- read off the face being cast.
--
-- PARAMETRIC in the keyword for Parun.Types.Cycling's reason: a Cost can name a
-- Keyword, and Keyword names this. Only @KeywordCost Keyword.Keyword@ is ever
-- written.
data KeywordCost keyword
  = -- | CR 702.35a / 702.94a / 702.143a: the cost the card states -- madness
    -- {2}{G}, miracle {R}, foretell {1}{U}.
    Stated (Cost.Cost keyword)
  | -- | CR 118.7: the mana cost of the face being cast (CR 712.8b, 709.3a),
    -- reduced by this amount, {0} for the mana cost itself -- Falkenrath
    -- Gorger's madness, Aminatou, Veil Piercer's miracle, Dream Devourer's
    -- foretell. docs/decisions/which-face-prices-a-granted-madness-or-miracle-cost.md.
    ManaCostReducedBy ManaCost.ManaCost
  deriving (Eq, Ord, Show)
