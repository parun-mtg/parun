{-# LANGUAGE Safe #-}

module Parun.Types.StateBasedAction where

-- | A state-based action a player's permanents can be exempted from.
data StateBasedAction
  = -- | CR 704.5f: a creature with toughness 0 or less.
    ZeroToughness
  | -- | CR 704.5i: a planeswalker with loyalty 0.
    ZeroLoyalty
  | -- | CR 704.5j: the legend rule.
    LegendRule
  | -- | CR 704.5z: Roles one player controls on this permanent, all but the newest.
    RoleRule
  | -- | CR 704: every one, those about the player themselves included.
    Every
  deriving (Bounded, Enum, Eq, Ord, Show)
