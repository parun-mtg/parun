{-# LANGUAGE Safe #-}

module Parun.Types.CountedLoyalty where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken

-- | A planeswalker whose loyalty counters are as many as some permanents
-- (docs/decisions/what-a-loyalty-that-counts-permanents-does.md).
data CountedLoyalty = MkCountedLoyalty
  { -- | The permanents counted, asked from the planeswalker; a loss sacrifices them.
    permanents :: Filter.Filter Keyword.Keyword,
    -- | CR 111.2: what a gain creates, one for each loyalty.
    token :: VanillaCreatureToken.VanillaCreatureToken
  }
  deriving (Eq, Ord, Show)
