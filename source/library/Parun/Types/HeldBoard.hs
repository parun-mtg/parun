{-# LANGUAGE Safe #-}

module Parun.Types.HeldBoard where

import qualified Parun.Types.PendingTrigger as PendingTrigger

-- | CR 603.8: a board that armed a state trigger, beside what it armed
-- (Parun.Engine.Event.Trigger.holdBoard). `state` is the whole game, as in
-- Parun.Types.Snapshots.
data HeldBoard state = MkHeldBoard
  { board :: !state,
    -- | Every state trigger armed on `board`, one an earlier board also armed
    -- included: Parun.Engine.Event.Trigger.stateTriggersArmedOn of it, kept so
    -- that no later scan reads the board again.
    armed :: ![PendingTrigger.PendingTrigger]
  }
  deriving (Eq, Ord, Show)
