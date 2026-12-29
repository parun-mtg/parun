{-# LANGUAGE Safe #-}

module Parun.Types.Counter where

import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Counter arm (#1507): CR 701.6's keyword
-- action, not CR 122's counters (Parun.Types.CounterKind).
--
-- `slot` is where the count of what CR 701.6a actually countered is written,
-- for a later effect of the same resolution to read as Quantity.InSlot, and the
-- countered objects themselves (CR 608.2h, 707.10). It is the FUNNEL's answer
-- rather than the sweep's: a spell CR 113.6g or CR 613.11 protects was named
-- and was not countered.
--
-- The count is of spells and abilities both, unnarrowed. A card that counters
-- both and counts only one kind would need the narrowing here.
--
-- `sources` is where the PERMANENTS whose abilities were countered are written
-- (CR 113.7), as a group for a later effect of the same resolution (Green
-- Slime). A countered spell has none, and a source that has left the
-- battlefield is no permanent, so neither is in it.
--
-- `instead` is where a countered SPELL goes rather than CR 701.6a's graveyard
-- (Parun.Types.CounterDestination).
data Counter = MkCounter
  { ref :: ObjectRef.ObjectRef,
    slot :: Maybe SlotName.SlotName,
    sources :: Maybe SlotName.SlotName,
    instead :: Maybe CounterDestination.CounterDestination
  }
  deriving (Eq, Ord, Show)
