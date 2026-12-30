{-# LANGUAGE Safe #-}

module Parun.Types.PutCountersFrom where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PutCountersFrom arm (CR 122.8), which
-- names no count: what crosses is a per-kind tally. `kind` is Nothing for every
-- kind the first object had and Just for that kind's tally alone.
--
-- `from` and `ref` naming the SAME permanent is CR 701.10e's doubling, all in
-- one placement.
--
-- NOT Parun.Types.MoveCounters: the counters ceased to exist when the object
-- left the battlefield (CR 122.2), so there is nothing left to remove.
--
-- `from` may instead be Parun.Engine.Binding's reserved thoseKinds slot, whose
-- tally is what the trigger's own event put (CR 122.6) rather than all an
-- object has.
data PutCountersFrom = MkPutCountersFrom
  { from :: SlotName.SlotName,
    kind :: Maybe (CounterKind.CounterKind Keyword.Keyword),
    ref :: ObjectRef.ObjectRef,
    -- | CR 608.2c: who puts them; Nothing is the resolution's controller.
    putter :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
