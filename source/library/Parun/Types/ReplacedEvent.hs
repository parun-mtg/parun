{-# LANGUAGE Safe #-}

module Parun.Types.ReplacedEvent where

import qualified Parun.Types.Zone as Zone

-- | CR 614.1: the event of an object a waiting replacement or prevention effect
-- watches for, never what happens instead.
data ReplacedEvent
  = -- | Damage dealt to it (CR 120.3).
    Damage
  | -- | Its destruction (CR 701.8a), as a regeneration shield replaces (CR 701.19a).
    Destruction
  | -- | Its being tapped for mana (CR 106.12b).
    TappedForMana
  | -- | Its move to this zone, or to any (CR 400.7).
    ZoneChange (Maybe Zone.Zone)
  deriving (Eq, Ord, Show)
