{-# LANGUAGE Safe #-}

module Parun.Types.HandedChoice where

import qualified Parun.Types.CombatDeclaration as CombatDeclaration

-- | Which of a player's choices Parun.Types.PlayerEffect's YouChoose hands to
-- another player.
data HandedChoice
  = -- | CR 508.1a / 509.1a: a combat declaration (Master Warcraft).
    Declaration CombatDeclaration.CombatDeclaration
  | -- | CR 701.38a: each vote the player casts (Illusion of Choice).
    Votes
  | -- | CR 601.2c / 603.3d / 115.7: how many targets the player chooses, and which (Gleemax).
    Targets
  deriving (Eq, Ord, Show)
