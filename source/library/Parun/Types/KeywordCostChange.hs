{-# LANGUAGE Safe #-}

module Parun.Types.KeywordCostChange where

import qualified Numeric.Natural as Natural

-- | CR 601.2f: what effects do to the cost a keyword offers (Catalyst Stone's
-- "flashback costs"), all of it generic mana, applied to that part of a cost
-- before the rest of the total is
-- (docs/decisions/whether-a-discount-on-a-keywords-cost-reaches-the-rest-of-the-total.md).
data KeywordCostChange = MkKeywordCostChange
  { -- | The generic mana the keyword's cost goes up by.
    more :: Natural.Natural,
    -- | The generic mana it then goes down by, as far as it has any (CR 118.7a).
    less :: Natural.Natural,
    -- | The generic mana in the cost adjusted that is no part of the keyword's:
    -- a kicker's, say (CR 118.8).
    beside :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | No effect changes the keyword's cost.
none :: KeywordCostChange
none = MkKeywordCostChange 0 0 0
