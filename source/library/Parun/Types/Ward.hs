{-# LANGUAGE Safe #-}

module Parun.Types.Ward where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.KeywordCount as KeywordCount

-- | CR 702.21a: ward's cost, and CR 702.21b's X as a second field on it.
data Ward keyword = MkWard
  { -- | CR 702.21a: the cost, or whole costs to choose from; with @perEach@, one counted thing's.
    cost :: NonEmpty.NonEmpty (Cost.Cost keyword),
    -- | CR 702.21b: X as a multiplier on the cost, read as the ability resolves; Nothing for no X.
    --
    -- (data/scenarios/leaves-trigger's CR 702.21b scenarios)
    perEach :: Maybe (KeywordCount.KeywordCount keyword)
  }
  deriving (Eq, Ord, Show)
