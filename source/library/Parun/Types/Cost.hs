{-# LANGUAGE Safe #-}

module Parun.Types.Cost where

import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.ManaCost as ManaCost

-- | CR 118.1: a spell's cost (CR 601.2f) or an activated ability's activation
-- cost (CR 602.1a): a mana part plus the non-mana components.
--
-- `mana`'s two empty-looking cases are not interchangeable: Nothing is an
-- unpayable cost (CR 118.6), as in Face.manaCost (CR 202.1), and Just
-- (MkManaCost []) is {0}, which is payable (CR 118.5, 118.5a).
data Cost keyword = MkCost
  { mana :: Maybe ManaCost.ManaCost,
    components :: [CostComponent.CostComponent keyword]
  }
  deriving (Eq, Ord, Show)
