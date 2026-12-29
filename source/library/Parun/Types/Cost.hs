{-# LANGUAGE Safe #-}

module Parun.Types.Cost where

import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.ManaCost as ManaCost

-- | CR 118.1: a spell's cost (CR 601.2f) or an activated ability's activation
-- cost (CR 602.1a): a mana part plus the non-mana components.
--
-- `mana`'s two empty-looking cases are NOT interchangeable. Nothing is an
-- UNPAYABLE cost (CR 118.6), as in Face.manaCost (CR 202.1). Just (MkManaCost
-- []) is {0}, which is real and payable (CR 118.5, 118.5a).
--
-- PARAMETRIC in the keyword because CR 702.29e's cycling carries a Cost and a
-- Filter can name a Keyword. Every caller writes `Cost Keyword.Keyword`.
data Cost keyword = MkCost
  { mana :: Maybe ManaCost.ManaCost,
    components :: [CostComponent.CostComponent keyword]
  }
  deriving (Eq, Ord, Show)
