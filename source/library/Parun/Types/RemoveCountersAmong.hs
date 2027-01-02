{-# LANGUAGE Safe #-}

module Parun.Types.RemoveCountersAmong where

import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.WhichCounters as WhichCounters

-- | The payload of Parun.Types.Effect's RemoveCountersAmong arm: counters of
-- one kind, or of any, off the permanents an ObjectRef names, the resolving
-- controller dividing them (CR 608.2d); of any kind, off the players its slot
-- names too (CR 122.1). `tally` binds how many came off.
data RemoveCountersAmong = MkRemoveCountersAmong
  { count :: RemovalCount.RemovalCount,
    from :: ObjectRef.ObjectRef,
    kind :: WhichCounters.WhichCounters Keyword.Keyword,
    tally :: Maybe SlotName.SlotName,
    -- | CR 101.4: each of these players takes that many off those of them they control, all at once.
    --
    -- Nothing is the resolving controller, off any of them.
    removers :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
