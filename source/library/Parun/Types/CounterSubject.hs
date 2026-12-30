{-# LANGUAGE Safe #-}

module Parun.Types.CounterSubject where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.KeywordFamily as KeywordFamily

-- | CR 614.1 / 614.16: the SUBJECT of a counter-scaling replacement's clause,
-- what its "would put" is said of (Parun.Engine.Replacement.matchesPutter).
data CounterSubject
  = -- | CR 614.16: "if an EFFECT would put", Just narrowing to abilities of this keyword family.
    --
    -- So it misses CR 715.3c's lore counter and CR 120.3's damage results
    -- (CR 609.1).
    ByEffect (Maybe KeywordFamily.KeywordFamily)
  | -- | "If YOU would put", read against CR 109.5's "you"; every cause names a player.
    ByPlayer ControllerRelation.ControllerRelation
  | -- | "If counters would be put": every placement, including one the game performs by rule.
    --
    -- Vizier of Remedies needs it: the counters CR 120.3d's wither and infect
    -- damage leave are put on by a rule, so ByEffect would miss them.
    ByAnything
  deriving (Eq, Ord, Show)
