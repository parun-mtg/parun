{-# LANGUAGE Safe #-}

module Parun.Types.PutCountersPart where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | One placement of a Parun.Types.PutCounters instruction, all of whose
-- placements are a single action (CR 608.2f): Unexpected Fangs' "a lifelink
-- counter on target creature". Parun.Types.DamagePart's shape.
data PutCountersPart = MkPutCountersPart
  { kind :: CounterKind.CounterKind Keyword.Keyword,
    -- | PutCounters.alternatives' reading (CR 608.2d).
    alternatives :: [CounterKind.CounterKind Keyword.Keyword],
    quantity :: Quantity.Quantity,
    ref :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
