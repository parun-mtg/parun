{-# LANGUAGE Safe #-}

module Parun.Types.ExchangeZones where

import qualified Parun.Types.ExchangedZones as ExchangedZones
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 701.12d / 701.12f: the named players each exchange the cards in some of
-- their zones.
data ExchangeZones = MkExchangeZones
  { player :: PlayerRef.PlayerRef,
    zones :: ExchangedZones.ExchangedZones
  }
  deriving (Eq, Ord, Show)
