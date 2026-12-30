{-# LANGUAGE Safe #-}

module Parun.Types.DealtDamage where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DamageKind as DamageKind

-- | What was dealt damage, however the reader names a recipient, and which
-- damage counts (CR 120.1).
data DealtDamage recipient = MkDealtDamage
  { recipient :: recipient,
    -- | Nothing for any damage; Just for CR 510.2's combat damage alone or CR 120.2b's other.
    kind :: Maybe DamageKind.DamageKind,
    -- | Nothing for any source; Just for a permanent of this type as it dealt it (CR 109.2).
    by :: Maybe CardType.CardType
  }
  deriving (Eq, Ord, Show)
