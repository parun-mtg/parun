{-# LANGUAGE Safe #-}

module Parun.Types.HybridPhyrexian where

import qualified Parun.Types.Color as Color

-- | CR 107.4f's hybrid Phyrexian symbol: the two colours whose mana may pay it,
-- the third way -- 2 life -- being the rule's and not a field.

-- Each field is a Color and not a ManaType: CR 107.4f's ten symbols are pairs
-- of COLOURS.
--
-- Ordered because @{G/U/P}@ and @{U/G/P}@ are different printed text and must
-- survive a round trip, though they mean the same.
data HybridPhyrexian = MkHybridPhyrexian
  { left :: Color.Color,
    right :: Color.Color
  }
  deriving (Eq, Ord, Show)
