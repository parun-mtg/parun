{-# LANGUAGE Safe #-}

module Parun.Types.EventGroup where

import qualified Numeric.Natural as Natural

-- | CR 704.3 / CR 608.2f: which recorded events were one event. Two entries of
-- TurnRegisters.events are simultaneous exactly when their groups are equal,
-- which CR 603.10a's look-back reads.
--
-- Opaque: nothing reads the number, and the Ord instance only says which of two
-- groups is later. Gaps in the sequence mean nothing.
--
-- Parun.Engine.Event.Record.recordEvent allocates one per event, frozen for the
-- duration of Parun.Engine.Event.Record.simultaneously.
newtype EventGroup = MkEventGroup
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | The group a game's first event is stamped with. Groups only ever increase within a game.
first :: EventGroup
first = MkEventGroup 0

-- | The next group to mint.
next :: EventGroup -> EventGroup
next = MkEventGroup . (+ 1) . unwrap
