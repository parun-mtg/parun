{-# LANGUAGE Safe #-}

module Parun.Types.WhichCounters where

import qualified Parun.Types.CounterKind as CounterKind

-- | CR 122.1: which counters a removal or a counter trigger reaches: one kind,
-- or any kind, where each counter taken is the payer's choice of kind as well
-- as of permanent.
data WhichCounters keyword
  = -- | Counters of this kind.
    OfKind (CounterKind.CounterKind keyword)
  | -- | Counters of any kind.
    OfAnyKind
  deriving (Eq, Ord, Show)
