{-# LANGUAGE Safe #-}

module Parun.Types.CounterClaim where

import qualified Data.Map.Strict as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.ObjectId as ObjectId

-- | What one payment takes out of the counters on objects (CR 118.3, 122.1):
-- Parun.Types.Claim's sibling for a resource an object holds many of, where a
-- claim there has each object once.
--
-- PARAMETRIC in the keyword for the CounterKind it carries, exactly as
-- Parun.Types.CounterKind is.
data CounterClaim keyword = MkCounterClaim
  { -- | Every counter that could serve, as how many of each kind each object
    -- carries.
    carried :: Map.Map (ObjectId.ObjectId, CounterKind.CounterKind keyword) Natural.Natural,
    -- | How many counters it takes, at the least.
    count :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
