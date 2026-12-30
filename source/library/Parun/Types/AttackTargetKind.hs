{-# LANGUAGE Safe #-}

module Parun.Types.AttackTargetKind where

-- | Which of CR 506.3's three attackable things an announcement names:
-- Parun.Types.AttackTarget stripped of its payload, one arm per arm.
data AttackTargetKind
  = -- | CR 506.3: the defending player themselves.
    OfPlayer
  | -- | CR 306.6: a planeswalker that player controls.
    OfPlaneswalker
  | -- | CR 310.5: a battle that player protects (CR 310.9b).
    OfBattle
  deriving (Bounded, Enum, Eq, Ord, Show)
