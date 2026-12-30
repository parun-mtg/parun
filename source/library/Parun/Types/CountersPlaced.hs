{-# LANGUAGE Safe #-}

module Parun.Types.CountersPlaced where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 122.6: a player put counters of one kind on an object, with both counts,
-- since a threshold crossing (CR 715.2b) needs both. `putter` is CR 122.6a's.
-- `snapshot` is the object as the counters landed (CR 608.2i).
data CountersPlaced = MkCountersPlaced
  { putter :: PlayerId.PlayerId,
    object :: ObjectId.ObjectId,
    kind :: CounterKind.CounterKind Keyword.Keyword,
    before :: Natural.Natural,
    after :: Natural.Natural,
    snapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
