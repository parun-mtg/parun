{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ExchangeZones where

import qualified Data.Data as Data
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.ZonePair as ZonePair

-- | CR 701.12d / 701.12f: the named players each exchange the cards in two of
-- their own zones.
data ExchangeZones = MkExchangeZones
  { player :: PlayerRef.PlayerRef,
    zones :: ZonePair.ZonePair
  }
  deriving (Data.Data, Eq, Ord, Show)
