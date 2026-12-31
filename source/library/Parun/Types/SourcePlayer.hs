{-# LANGUAGE Safe #-}

module Parun.Types.SourcePlayer where

import qualified Numeric.Natural as Natural

-- | Which players an ability's source names, read off the source itself by
-- Parun.Engine.SourceContext.sourcePlayersOf.
data SourcePlayer
  = -- | CR 109.5: the source's controller, where a filter's "you" is someone else.
    Controller
  | -- | CR 303.4b: the player the source enchants.
    Enchanted
  | -- | CR 303.4b / 110.2: the controller of the object the source is attached to.
    HostController
  | -- | CR 607.2d: the source's chosen player, or each of several (Sower of Discord).
    Chosen
  | -- | CR 607.2f: who last chose for the source its word at this 1-based position.
    LastChoseWord Natural.Natural
  | -- | CR 508.5: the attacking source's defending player, or the one before it was removed.
    Defending
  | -- | CR 805.10c: who controls the attackers it blocks or blocked; if none, any attacking player.
    Attacking
  | -- | CR 508.1b: players the source attacked this turn, never by a planeswalker or a battle.
    AttackedThisTurn
  | -- | CR 108.3: the source's owner.
    Owner
  deriving (Eq, Ord, Show)
