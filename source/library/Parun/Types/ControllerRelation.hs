{-# LANGUAGE Safe #-}

module Parun.Types.ControllerRelation where

import qualified Data.Set as Set
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer

-- | CR 614.1 / 109.5: whose object a replacement's pattern admits, relative to
-- the candidate's "you" (ReplacementCandidate.controller): a permanent's
-- controller, or a resolved ability's controller for a floating row.
--
-- Judged by Parun.Engine.Replacement.relationHolds, whatever player the pattern
-- reads it for. The scenario
-- data/scenarios/team/cr-102-3-a-teammate-s-card-is-not-put-into-an-opponent-s-graveyard.json
-- proves Related Opponent is CR 102.3's.
data ControllerRelation
  = -- | The player in this relation to the candidate's "you" (CR 109.5, 102.3).
    Related PlayerRelation.PlayerRelation
  | -- | CR 108.3 / 303.4b / 508.5 / 607.2d: the player the source names.
    NamedBySource SourcePlayer.SourcePlayer
  | -- | CR 601.2c / 608.2b: the players a slot of the INSTALLING resolution names
    -- -- Plagiarize's "if target player would draw". Parun.Engine.Resolve.Effect
    -- bakes it into Among as the row is installed; unbaked, only
    -- Filter.IsAttackingPlayer reads it, off the resolution's or trigger's own slots.
    InSlot SlotName.SlotName
  | -- | The players a resolution named, baked when its row was installed: an
    -- InSlot's, or a skip's (Fatigue, an extra turn's taker). Runtime-only: a
    -- card cannot name a PlayerId, and Parun.EffectLintSpec keeps the pool from
    -- authoring one.
    Among (Set.Set PlayerId.PlayerId)
  | -- | CR 800.5 / 103.1: this neighbor of the candidate's "you", or of the
    -- one player a slot names -- Bowie Base One's "the player to your left",
    -- Caught in a Parallel Universe's "the player to their left". PlayerRef's
    -- arm of the same name is the player rather than a test.
    Neighbor Neighbor.Neighbor (Maybe SlotName.SlotName)
  deriving (Eq, Ord, Show)
