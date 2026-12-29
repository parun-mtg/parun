{-# LANGUAGE Safe #-}

module Parun.Types.RemoveCounters where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's RemoveCounters arm. The `quantity` is
-- read per permanent, so a division's part (Quantity.Share) is each one's
-- own; the ObjectRef's members are all served at once (CR 608.2f).
--
-- `tally` is where the count of counters ACTUALLY removed, summed over the
-- permanents, is written, for a later effect of the same resolution to read as
-- Quantity.InSlot (Ashling the Pilgrim's "THAT MUCH damage"). By then the
-- counters are off (CR 608.2c), and a Quantity.ObjectCounters read would answer
-- 0.
data RemoveCounters = MkRemoveCounters
  { kind :: CounterKind.CounterKind Keyword.Keyword,
    quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef,
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
