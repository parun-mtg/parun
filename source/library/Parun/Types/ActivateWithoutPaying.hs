{-# LANGUAGE Safe #-}

module Parun.Types.ActivateWithoutPaying where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.Effect's ActivateWithoutPaying arm: the
-- resolving controller activates the ability with this activation cost of each
-- permanent the filter matches, its own cost unpaid
-- (docs/decisions/whether-an-instruction-to-activate-an-ability-pays-its-cost.md).
data ActivateWithoutPaying = MkActivateWithoutPaying
  { -- | CR 602.1a: the activation cost that names the ability ("the {5}{G}{U} ability").
    cost :: Cost.Cost Keyword.Keyword,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
