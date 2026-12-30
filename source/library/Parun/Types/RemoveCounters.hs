{-# LANGUAGE Safe #-}

module Parun.Types.RemoveCounters where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's RemoveCounters arm. The `quantity` is
-- read per permanent, so a division's part (Quantity.Share) is each one's own;
-- the ObjectRef's members are all served at once (CR 608.2f).
--
-- `tally` binds how many were ACTUALLY removed, summed, for a later
-- Quantity.InSlot: by then the counters are off (CR 608.2c), and a
-- Quantity.ObjectCounters read would answer 0.
data RemoveCounters = MkRemoveCounters
  { kind :: CounterKind.CounterKind Keyword.Keyword,
    quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef,
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
