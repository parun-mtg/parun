{-# LANGUAGE Safe #-}

module Parun.Types.CounterSubject where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.KeywordFamily as KeywordFamily

-- | CR 614.1 / 614.16: the SUBJECT of a counter-scaling replacement's clause --
-- what its "would put" is said of. Read by
-- Parun.Engine.Replacement.matchesPutter against the Parun.Types.CounterCause
-- riding the event; which keyword's ability an effect is of is read live off
-- Scratch.causing.
data CounterSubject
  = -- | CR 614.16: "if an EFFECT would put one or more counters on a permanent
    -- you control" (Doubling Season): a resolving spell or ability's effect,
    -- or another replacement or prevention effect. So this subject misses CR
    -- 715.3c's lore counter and CR 120.3's damage results (CR 609.1).
    --
    -- Just narrows to the effect of a resolving ability a keyword of this
    -- family represents (CR 702.43a; Zabaz, the Glimmerwasp).
    ByEffect (Maybe KeywordFamily.KeywordFamily)
  | -- | "If YOU would put", "if an OPPONENT would put" -- Vorinclex, Monstrous
    -- Raider. CR 109.5 reads the relation against the candidate's "you". Every
    -- cause names a player, so this subject reaches all of them,
    -- narrowed by which player that is.
    ByPlayer ControllerRelation.ControllerRelation
  | -- | "If one or more +1/+1 counters would be put on a creature you control" --
    -- Hardened Scales, Corpsejack Menace, Vizier of Remedies. The clause names
    -- neither an effect nor a player, so CR 614.1's general reading applies and
    -- every placement is reached, including one the game performs by rule. The
    -- widest of the three, and the one that tells Vizier of Remedies apart from
    -- the other two: the -1/-1 counters CR 120.3d's wither and infect damage
    -- leave are put on by a rule, so ByEffect would miss them.
    ByAnything
  deriving (Eq, Ord, Show)
