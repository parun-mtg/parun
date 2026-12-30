{-# LANGUAGE Safe #-}

module Parun.Types.EachCardInExiledPile where

import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 607.2a: every card in exile in one of the effect's source's linked
-- piles, narrowed by the optional Filter, or only the top card of one.
data EachCardInExiledPile = MkEachCardInExiledPile
  { pile :: ExiledPile.ExiledPile,
    filter :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 701.24a: only the first card the Filter admits, in the pile's arrival order.
    top :: Bool,
    -- | CR 608.2h: also the pile's cards that have left exile, each as it last existed there.
    departed :: Bool
  }
  deriving (Eq, Ord, Show)
