{-# LANGUAGE Safe #-}

module Parun.Types.AgainstExiledPile where

import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.Quantity's AgainstExiledPile arm: which of the
-- source's CR 607.2a linked piles to aim at, which of its cards count, then what
-- to read off each of those.
--
-- PARAMETRIC in the quantity for Parun.Types.AgainstSlot's reason: the inner value
-- is a whole Quantity and Quantity names this record. `filter` shadows the
-- Prelude's, Parun.Types.Count's naming.
data AgainstExiledPile quantity = MkAgainstExiledPile
  { pile :: ExiledPile.ExiledPile,
    -- | The cards of the pile that count: "the exiled CREATURE card"
    -- (Phyrexian Ingester), and @And []@ for "the exiled card".
    filter :: Filter.Filter Keyword.Keyword,
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
