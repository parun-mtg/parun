{-# LANGUAGE Safe #-}

module Parun.Types.TapCause where

-- | CR 701.26a: why a permanent is tapped, as far as a prohibition or a trigger asks.
data TapCause
  = -- | Its declaration as an attacker taps it (CR 508.1f).
    DeclaredAsAttacker
  | -- | Anything else: a cost, an effect, regeneration (CR 701.19a).
    OtherTap
  deriving (Bounded, Enum, Eq, Ord, Show)
