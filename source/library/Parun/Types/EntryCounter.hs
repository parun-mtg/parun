{-# LANGUAGE Safe #-}

module Parun.Types.EntryCounter where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | One kind of counter an effect says an object enters with (CR 122.6), and
-- which entrant gets it: EntryRiders.counters' key.
--
-- `onlyIf` is read against the permanent as it would exist on the battlefield
-- (CR 614.12), in the entrant's own context, so it can ask only after the
-- entrant's characteristics. It is part of the key because one kind could carry
-- two gates. A condition on the card before it moves goes in the count instead
-- (CR 608.2h).
data EntryCounter = MkEntryCounter
  { kind :: CounterKind.CounterKind Keyword.Keyword,
    onlyIf :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)

-- | Counters of a kind every entrant gets (CR 122.6).
unconditional :: CounterKind.CounterKind Keyword.Keyword -> EntryCounter
unconditional k = MkEntryCounter {kind = k, onlyIf = Nothing}
