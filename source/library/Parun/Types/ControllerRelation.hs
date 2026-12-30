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
-- (data/scenarios/team/cr-102-3-a-teammate-s-card-is-not-put-into-an-opponent-s-graveyard.json)
data ControllerRelation
  = -- | The player in this relation to the candidate's "you" (CR 109.5, 102.3).
    Related PlayerRelation.PlayerRelation
  | -- | CR 108.3 / 303.4b / 508.5 / 607.2d: the player the source names.
    NamedBySource SourcePlayer.SourcePlayer
  | -- | CR 601.2c / 608.2b: the players an installing resolution's slot names, baked into Among.
    --
    -- Unbaked, only Filter.IsAttackingPlayer reads it, off the resolution's or
    -- trigger's own slots.
    InSlot SlotName.SlotName
  | -- | The players a resolution named, baked in; no card authors one (Parun.EffectLintSpec).
    Among (Set.Set PlayerId.PlayerId)
  | -- | CR 800.5 / 103.1: this neighbor of the candidate's "you", or of the player a slot names.
    Neighbor Neighbor.Neighbor (Maybe SlotName.SlotName)
  deriving (Eq, Ord, Show)
