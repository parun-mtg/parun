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
  deriving (Eq, Ord, Show)
