{-# LANGUAGE Safe #-}

module Parun.Types.Counter where

import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.6's keyword action, not CR 122's counters (Parun.Types.CounterKind).
--
-- `slot` binds how many spells and abilities were actually countered
-- (CR 701.6a), and the countered objects (CR 608.2h, 707.10). One that
-- CR 113.6g or CR 613.11 protects was named and was not countered.
--
-- `sources` binds the permanents whose abilities were countered (CR 113.7), as
-- a group. A countered spell has none, and a source that has left the
-- battlefield is no permanent.
--
-- `instead` is where a countered SPELL goes rather than CR 701.6a's graveyard.
data Counter = MkCounter
  { ref :: ObjectRef.ObjectRef,
    slot :: Maybe SlotName.SlotName,
    sources :: Maybe SlotName.SlotName,
    instead :: Maybe CounterDestination.CounterDestination
  }
  deriving (Eq, Ord, Show)
