{-# LANGUAGE Safe #-}

module Parun.Types.LoggedEvent where

import qualified Data.Set as Set
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.PlayerId as PlayerId

-- | One entry in CR 608.2i's log of what happened this turn
-- (Parun.Types.TurnRegisters.events): the event, and the group it is
-- simultaneous with (CR 704.3 / CR 608.2f).
data LoggedEvent = MkLoggedEvent
  { group :: EventGroup.EventGroup,
    event :: !GameEvent.GameEvent,
    -- | CR 400.2: the only players told of it, for one naming a card hidden in a hand.
    audience :: !(Maybe (Set.Set PlayerId.PlayerId))
  }
  deriving (Eq, Ord, Show)

-- | An entry that names no hidden card.
logged :: EventGroup.EventGroup -> GameEvent.GameEvent -> LoggedEvent
logged g e = MkLoggedEvent {group = g, event = e, audience = Nothing}
