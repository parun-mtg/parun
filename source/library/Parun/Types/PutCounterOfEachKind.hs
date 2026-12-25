{-# LANGUAGE Safe #-}

module Parun.Types.PutCounterOfEachKind where

import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PutCounterOfEachKind arm (CR 122.1,
-- 122.6): Exotic Pets' "for each kind of counter among creatures you control,
-- put a counter of that kind on either of those tokens", and Aragorn, Company
-- Leader's "one of each of those kinds of counters".
--
-- Not Parun.Types.PutCounters, whose one kind the card settles: here the kinds
-- are read off a group, its keywords or a trigger event
-- (Parun.Types.CounterKindsFrom). Not Parun.Types.PutCountersFrom either, which
-- copies one object's tally (CR 122.8), or a trigger event's, where this puts
-- ONE counter of each kind.
data PutCounterOfEachKind = MkPutCounterOfEachKind
  { -- | Where the kinds are read, each kind once however many members bear
    -- it.
    among :: CounterKindsFrom.CounterKindsFrom,
    -- | Which of those kinds are put, and whether the controller may put
    -- another kind or none instead (CR 608.2d). Elided when every one is.
    kinds :: KindsPut.KindsPut,
    -- | Whether an object already bearing the kind gets none: Aven Courier's
    -- "if it doesn't have a counter of that kind on it". Elided rather than
    -- written false.
    onlyLacking :: Bool,
    -- | Where each kind's counter goes, asked once PER KIND (CR 608.2d), so an
    -- ObjectRef.OneAmong is Exotic Pets' "either of those tokens", chosen
    -- kind by kind.
    ref :: ObjectRef.ObjectRef,
    -- | Where the number of counters it put is bound, zero included:
    -- Kathril, Aspect Warper's "for each counter put on a creature this way".
    -- Parun.Types.RemoveCounters' tally. Elided rather than written null.
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
