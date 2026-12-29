{-# LANGUAGE Safe #-}

module Parun.Types.InZone where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Zone as Zone

-- | CR 400.1's scope for a count: which zone to look in, and whose copy of it.
--
-- A library, a hand and a graveyard are each one player's; the other zones are
-- shared, so their reference can only be @PlayerRef.Relative AnyPlayer@.
-- Parun.Codec.InZone checks it at the decoder.
data InZone = MkInZone
  { zone :: Zone.Zone,
    player :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
