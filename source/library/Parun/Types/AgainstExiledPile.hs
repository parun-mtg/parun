{-# LANGUAGE Safe #-}

module Parun.Types.AgainstExiledPile where

import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.Quantity's AgainstExiledPile arm: which of the
-- source's CR 607.2a linked piles to aim at, which of its cards count, then
-- what to read off each of those.
--
-- Parametric in the quantity because Quantity names this record.
data AgainstExiledPile quantity = MkAgainstExiledPile
  { pile :: ExiledPile.ExiledPile,
    -- | The cards of the pile that count.
    filter :: Filter.Filter Keyword.Keyword,
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
