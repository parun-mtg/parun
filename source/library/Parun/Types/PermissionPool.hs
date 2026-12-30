{-# LANGUAGE Safe #-}

module Parun.Types.PermissionPool where

import qualified Parun.Types.ExiledPile as ExiledPile

-- | CR 601.3 / 607.2a: which cards of the zone a CR 601.3 permission opens it
-- reaches, before its Filter narrows them.
data PermissionPool
  = -- | Every card in the zone.
    EveryCard
  | -- | CR 607.2a: only the cards in one of the permission's source's linked piles.
    InExiledPile ExiledPile.ExiledPile
  | -- | CR 109.5: only cards in exile put there by a spell or ability "you" controlled.
    ExiledByYou
  | -- | CR 404.1: only the top card of a graveyard, read as the cast is proposed.
    TopCard
  deriving (Eq, Ord, Show)
