{-# LANGUAGE Safe #-}

module Parun.Types.EventGroup where

import qualified Numeric.Natural as Natural

-- | CR 704.3 / CR 608.2f: which recorded events were ONE event. Every entry in
-- TurnRegisters.events carries one, and two entries are simultaneous exactly
-- when their groups are equal, which CR 603.10a's look-back reads and a flat
-- log cannot recover.
--
-- OPAQUE: nothing reads the number, and the Ord instance only says which of two
-- groups is later.
--
-- Allocated by Parun.Engine.Event.Record.recordEvent, one per event, and FROZEN
-- for the duration of Parun.Engine.Event.Record.simultaneously. Gaps in the
-- sequence mean nothing: a bracket that recorded no events still spends its
-- group.
newtype EventGroup = MkEventGroup
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | The group a game's first event is stamped with. Groups only ever increase
-- within a game, so this is a starting point rather than a value anything
-- compares against.
first :: EventGroup
first = MkEventGroup 0

-- | The next group to mint. Not exported as an Enum instance: succ is the only
-- arithmetic anything does on a group, and an Enum would offer the rest.
next :: EventGroup -> EventGroup
next = MkEventGroup . (+ 1) . unwrap
