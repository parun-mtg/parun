{-# LANGUAGE Safe #-}

module Parun.Types.PlayerActed where

import qualified Parun.Types.PlayerAction as PlayerAction

-- | CR 603.2: a player performed a Parun.Types.PlayerAction, beside the player
-- the `player` parameter names -- the actor itself on Parun.Types.GameEvent's
-- PlayerActed, and a Parun.Types.PlayerRelation to CR 109.5's "you" on
-- Parun.Types.PlayerActsTrigger -- and, in the `cause` parameter, the
-- Parun.Types.Cause of the act on the event, nothing on the trigger, which
-- Parun.Types.CausedBy narrows by it.
data PlayerActed cause player = MkPlayerActed
  { action :: PlayerAction.PlayerAction,
    player :: player,
    -- | CR 609.1: the spell or ability whose effect made the player act, read as
    -- Parun.Types.Moved's causedBy is.
    causedBy :: cause
  }
  deriving (Eq, Ord, Show)
