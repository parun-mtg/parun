{-# LANGUAGE Safe #-}

module Parun.Types.Transformed where

import qualified Data.Set as Set
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics

-- | CR 701.27a: a permanent turned over -- which permanent, and what it turned
-- into.

-- The object's PROJECTED characteristics, sampled the instant the turn
-- finished (CR 701.27f). The whole record and not the names alone: Cult of the
-- Waxing Moon asks for a creature that is not a Human.
--
-- Carried rather than re-derived when a trigger is matched: the CR 117.5 scan
-- runs after the board has moved on, and a permanent that turned twice in one
-- resolution would answer about the second turn on both events.
--
-- The CONTROLLER and the ATTACHMENTS ride beside them because CR 109.3 keeps
-- both out of an object's characteristics, while CR 603.10 pins them to
-- immediately after the event all the same: Neglected Heirloom's "when
-- equipped creature transforms" is checked after CR 704.5n has already
-- detached it from a creature that turned into a Vehicle. The attachments are
-- the attachers' IDS; an attacher's own appearance is rebuilt from the board
-- at the scan.
data Transformed = MkTransformed
  { object :: ObjectId.ObjectId,
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics,
    controller :: Maybe PlayerId.PlayerId,
    attachments :: Set.Set ObjectId.ObjectId,
    -- | CR 611.3a: the "as long as" clauses of its granted activated abilities
    -- that did not hold the instant the turn finished, which `characteristics`
    -- carries unasked (Parun.Engine.Projection.View.lapsedGrantsOf).
    -- data/scenarios/transform's Synthetic Turnabout Audit pair is the proof.
    lapsedGrants :: Set.Set Condition.Condition
  }
  deriving (Eq, Ord, Show)
