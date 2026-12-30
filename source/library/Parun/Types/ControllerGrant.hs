{-# LANGUAGE Safe #-}

module Parun.Types.ControllerGrant where

-- | What a permanent's Modification.GrantsController gives the player who
-- controls it: a fact about that player, not about a set of permanents.
data ControllerGrant
  = -- | CR 702.184c: station reads the tapped creature's toughness where it exceeds its power.
    StationsUsingToughness
  | -- | CR 702.179d: that player's speed can increase beyond 4.
    SpeedBeyondFour
  | -- | CR 510.1c: that player assigns the combat damage of each creature attacking them.
    AssignsAttackersCombatDamage
  deriving (Bounded, Enum, Eq, Ord, Show)
