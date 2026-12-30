{-# LANGUAGE Safe #-}

module Parun.Types.LoggedEvent where

import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent

-- | One entry in CR 608.2i's log of what happened this turn
-- (Parun.Types.TurnRegisters.events): the event, and the group it is
-- simultaneous with (CR 704.3 / CR 608.2f).
data LoggedEvent = MkLoggedEvent
  { group :: EventGroup.EventGroup,
    event :: !GameEvent.GameEvent
  }
  deriving (Eq, Ord, Show)
