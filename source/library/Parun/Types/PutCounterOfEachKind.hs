{-# LANGUAGE Safe #-}

module Parun.Types.PutCounterOfEachKind where

import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's PutCounterOfEachKind arm (CR 122.1,
-- 122.6): ONE counter of each kind, where Parun.Types.PutCountersFrom copies a
-- tally (CR 122.8).
data PutCounterOfEachKind = MkPutCounterOfEachKind
  { -- | Where the kinds are read, each kind once however many members bear it.
    among :: CounterKindsFrom.CounterKindsFrom,
    -- | Which kinds are put, and whether the controller may put another or none (CR 608.2d).
    kinds :: KindsPut.KindsPut,
    -- | Whether an object already bearing the kind gets none (Aven Courier).
    onlyLacking :: Bool,
    -- | Where each kind's counter goes, asked once PER KIND (CR 608.2d).
    ref :: ObjectRef.ObjectRef,
    -- | Where the number of counters it put is bound, zero included.
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
