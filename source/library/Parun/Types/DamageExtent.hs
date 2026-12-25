{-# LANGUAGE Safe #-}

module Parun.Types.DamageExtent where

-- | How Parun.Types.ObjectDamage reads the damage one object dealt or was dealt
-- (CR 120.1).
data DamageExtent
  = -- | CR 120.1: all of it, whoever the other side of each event was.
    Overall
  | -- | CR 120.1: the most of it between the object and any one recipient, or
    -- source beside DealtTo (Impact Resonance).
    GreatestPair
  deriving (Bounded, Enum, Eq, Ord, Show)
