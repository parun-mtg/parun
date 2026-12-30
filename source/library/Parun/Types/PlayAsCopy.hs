{-# LANGUAGE Safe #-}

module Parun.Types.PlayAsCopy where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 305.1 / 707.2: the payload of Parun.Types.PlayerEffect's PlayAsCopy arm.
-- The card played is bound at Parun.Engine.Binding.playedLand while
-- `original`'s filter is read, so Filter.ProducesColorOf names it.
data PlayAsCopy = MkPlayAsCopy
  { -- | Which cards in the player's hand may be played this way.
    cards :: Filter.Filter Keyword.Keyword,
    -- | CR 108.1: which cards of the Oracle reference one is chosen among, matched as printed.
    original :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
