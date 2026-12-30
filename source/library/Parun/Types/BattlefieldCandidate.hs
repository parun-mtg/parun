{-# LANGUAGE Safe #-}

module Parun.Types.BattlefieldCandidate where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | One permanent as CR 603.10's trigger scan needs to see it: who controlled
-- it (CR 603.3a), and what it looked like at that moment.
--
-- Parametric because the scan maps the projected characteristics to the
-- abilities that function on the battlefield. No field is strict: the entries
-- are thunks over that state, and forcing one costs a projection.
data BattlefieldCandidate a = MkBattlefieldCandidate
  { controller :: PlayerId.PlayerId,
    characteristics :: a,
    -- | CR 303.4b / 301.5a: the permanents attached then, even one CR 704.5m has since undone.
    attached :: Set.Set ObjectId.ObjectId,
    -- | CR 122.1 / 603.10: the counters on it then, none put on it since (CR 122.6).
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural
  }
  deriving (Eq, Ord, Show)

instance Functor BattlefieldCandidate where
  fmap f candidate = candidate {characteristics = f (characteristics candidate)}
