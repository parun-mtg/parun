{-# LANGUAGE Safe #-}

module Parun.Types.DamageKind where

-- | Whether a damage event is combat damage (CR 510) or damage from a resolving
-- spell or ability (CR 608). Toxic is scoped by it (CR 120.3g); lifelink
-- deliberately is not (CR 120.3f, 702.15d).
data DamageKind
  = Combat
  | Noncombat
  deriving (Bounded, Enum, Eq, Ord, Show)
