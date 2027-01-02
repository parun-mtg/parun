{-# LANGUAGE Safe #-}

module Parun.Types.OutsideOffer where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 400.11: which cards outside the game a
-- 'Parun.Types.OfferCast.OfferCast' puts on offer.
data OutsideOffer
  = -- | Every card the caster owns outside the game (CR 108.3b).
    Owned
  | -- | CR 400.11a: a player's sideboard, looked at by the caster, or the last card revealed from it at random until one matches the filter.
    Sideboard PlayerRef.PlayerRef (Maybe (Filter.Filter Keyword.Keyword))
  deriving (Eq, Ord, Show)
