{-# LANGUAGE Safe #-}

module Parun.Types.CountersOnThis where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.SlotName as SlotName

-- | This many counters of one kind, taken off or put on the permanent the cost
-- is on (CR 118.1), or the one a slot names.
data CountersOnThis keyword = MkCountersOnThis
  { kind :: CounterKind.CounterKind keyword,
    -- | CR 107.3a / 107.3i: an X is Announced, which Parun.Engine.Cost.substituteX fixes.
    count :: CostAmount.CostAmount,
    -- | CR 701.63a's "that permanent" where it is not the cost's own; Nothing where it is.
    holder :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
