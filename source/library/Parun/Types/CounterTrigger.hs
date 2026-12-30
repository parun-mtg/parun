{-# LANGUAGE Safe #-}

module Parun.Types.CounterTrigger where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.WhichCounters as WhichCounters

-- | CR 603.2 over CR 122.6's placement or a removal of counters. A player's
-- kind is on the Left (CR 107.14's energy).
data CounterTrigger = MkCounterTrigger
  { kind :: Either PlayerCounterKind.PlayerCounterKind (WhichCounters.WhichCounters Keyword.Keyword),
    motion :: CounterMotion.CounterMotion,
    holder :: CounterHolder.CounterHolder,
    -- | The count crossing N as the counters moved (CR 715.2b, CR 310.12b); Nothing reads none.
    threshold :: Maybe Natural.Natural,
    grouping :: CounterGrouping.CounterGrouping,
    -- | FirstTimeEachTurn: only the holder's first event this turn putting the kind on it.
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | CR 102.1: whose turn the counters must move during.
    scope :: TurnScope.TurnScope
  }
  deriving (Eq, Ord, Show)
