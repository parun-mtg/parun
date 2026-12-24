{-# LANGUAGE Safe #-}

module Parun.Types.EachCardInExiledPile where

import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 607.2a: every card in exile in one of the effect's source's linked
-- piles, narrowed by the optional Filter -- Hoarding Dragon's "the exiled
-- card", Synthetic Split Reliquary's "each card exiled with its warden
-- ability" -- or only the top card of one, Parallel Thoughts' "the top card
-- of the pile you exiled". `filter` shadows the Prelude's, Parun.Types.Count's naming.
--
-- The Filter is OPTIONAL: Parun.Types.Filter has no tautological arm, so the
-- whole pile has no other spelling.
data EachCardInExiledPile = MkEachCardInExiledPile
  { pile :: ExiledPile.ExiledPile,
    filter :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 701.24a: only the pile's top card, the first in the order a
    -- shuffled move gave it (Parun.Engine.Game.linkedPile's arrival order),
    -- after the Filter; nothing from an empty pile (Parallel Thoughts).
    top :: Bool,
    -- | CR 608.2h: also the pile's cards that have left exile, each as it last existed there (The Book of Vile Darkness).
    departed :: Bool
  }
  deriving (Eq, Ord, Show)
