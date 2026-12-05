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

-- | CR 603.2 over CR 122.6's placement or a removal: which kind (or any, CR
-- 122.1), a player's kind on the Left (CR 107.14's energy), which way, on what, whether the count must cross a threshold, and
-- per counter, per permanent or per batch (CR 603.2c), whether only the
-- holder's first such placement this turn counts, and on whose turn.
data CounterTrigger = MkCounterTrigger
  { kind :: Either PlayerCounterKind.PlayerCounterKind (WhichCounters.WhichCounters Keyword.Keyword),
    motion :: CounterMotion.CounterMotion,
    holder :: CounterHolder.CounterHolder,
    -- | The count crossing N the way the counters moved: CR 715.2b's "was less
    -- than N and became at least N" going on, CR 310.12b's last counter (N = 0)
    -- coming off. Nothing reads no count.
    threshold :: Maybe Natural.Natural,
    grouping :: CounterGrouping.CounterGrouping,
    -- | FirstTimeEachTurn: only the first event this turn that put counters of
    -- the trigger's kind on the holder, counted per holder (Stalwart
    -- Successor's any kind, U.S.S. Enterprise-D, Galaxy-Class's charge).
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | CR 102.1: whose turn the counters must move during (Brotherhood
    -- Scribe's "during your turn").
    scope :: TurnScope.TurnScope
  }
  deriving (Eq, Ord, Show)
