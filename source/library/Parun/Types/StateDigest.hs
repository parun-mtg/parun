{-# LANGUAGE Safe #-}

module Parun.Types.StateDigest where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Fingerprint as Fingerprint
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 733.3: a game state as Parun.Engine.Fragmented.digest leaves it for
-- comparison, its object ids and timestamps renumbered by rank (CR 400.7).
-- Cheap fields and a fingerprint are compared first, so most pairs that differ
-- never render `canonical`.
data StateDigest = MkStateDigest
  { -- | Compared first: priority, passes, stack, step; object and battlefield counts, mana, hands.
    cheap :: ((Maybe PlayerId.PlayerId, Set.Set PlayerId.PlayerId, Int, Phase.Phase), (Int, Int, Map.Map PlayerId.PlayerId Mana.Mana, Map.Map PlayerId.PlayerId Int)),
    -- | Compared next: a lazy hash of id-free fields, equal wherever `canonical` is.
    fingerprint :: Fingerprint.Fingerprint,
    -- | Compared last, lazily: what the digest keeps, rendered with ids and timestamps as ranks.
    canonical :: String,
    -- | The rank `canonical` gives each object id, to compare choices under the same renaming.
    objectRanks :: Map.Map Natural.Natural Int,
    -- | The dropped TurnRegisters.events, uncompared, so a recurrence can ask which the loop wrote.
    events :: Seq.Seq LoggedEvent.LoggedEvent,
    -- | The dropped TurnRegisters.activationsThisTurn, carried the same way.
    activations :: Seq.Seq PastActivation.PastActivation,
    -- | CR 807.4b: the same two logs of each parked Grand Melee turn, by its marker's number.
    parkedLogs :: Map.Map Natural.Natural (Seq.Seq LoggedEvent.LoggedEvent, Seq.Seq PastActivation.PastActivation)
  }
  deriving (Show)

instance Eq StateDigest where
  a == b = compare a b == EQ

instance Ord StateDigest where
  compare x y = compare (cheap x) (cheap y) <> compare (fingerprint x) (fingerprint y) <> compare (canonical x) (canonical y)
