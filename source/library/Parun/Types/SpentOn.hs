{-# LANGUAGE Safe #-}

module Parun.Types.SpentOn where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ClauseIndex as ClauseIndex

-- | What spends a per-turn trigger limit (Parun.Types.TriggerLimit's
-- PerTurn): the ability triggering, or its controller taking the
-- instruction the limit qualifies.
data SpentOn
  = -- | Spent as the ability triggers, once or this many times each turn (CR 702.179d).
    Triggering Natural.Natural
  | -- | Spent as the clause it qualifies is taken, "do this only once each turn" (CR 603.2h).
    TakingInstruction ClauseIndex.ClauseIndex
  deriving (Eq, Ord, Show)
