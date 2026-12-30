{-# LANGUAGE Safe #-}

module Parun.Types.PlayerActed where

import qualified Parun.Types.PlayerAction as PlayerAction

-- | CR 603.2: a player performed a Parun.Types.PlayerAction. The `player`
-- parameter is the actor on Parun.Types.GameEvent's PlayerActed, and a relation
-- to CR 109.5's "you" on Parun.Types.PlayerActsTrigger; the `cause` parameter
-- is the act's Parun.Types.Cause on the event, and nothing on the trigger,
-- which Parun.Types.CausedBy narrows by it.
data PlayerActed cause player = MkPlayerActed
  { action :: PlayerAction.PlayerAction,
    player :: player,
    -- | CR 609.1: the spell or ability whose effect made the player act.
    causedBy :: cause
  }
  deriving (Eq, Ord, Show)
