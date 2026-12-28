{-# LANGUAGE Safe #-}

module Parun.Types.ObjectRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.RestrictedAction as RestrictedAction

-- | CR 101.2: one printed OBJECT PROHIBITION -- an effect saying a permanent
-- can't undergo one game action. Garland, Royal Kidnapper's third clause
-- ("creatures you control but don't own get +2/+2 and can't be sacrificed",
-- CR 701.21a), Unable to Scream's last ("it can't be turned face up", CR
-- 708), Airtight Alibi's last ("can't become suspected", CR 701.60a), The
-- City on the Edge of Forever's Human token ("permanents can't phase in", CR
-- 702.26c), Bound by Moonsilver's ("can't ... transform", CR 701.27a) and
-- Immerwolf's last ("Non-Human Werewolves you control can't transform") are
-- among the pool's printings.
--
-- NOT a Parun.Types.Modification, and that is a
-- rules distinction rather than a filing convenience: every arm of that type is
-- a CHARACTERISTIC change computed inside CR 613's layers, where CR 613.11 puts
-- this in the class of continuous effects that "affect game rules rather than
-- objects", and CR 101.2a holds rule 101.2 clear of adding abilities to objects and
-- removing them. no layer of Parun.Engine.Projection rewrites them.
--
-- CR 101.2 gives it force over whatever allows or directs the action, a cost
-- calling for a sacrifice included (CR 118.3).
--
-- A record rather than a sum: a prohibition names an action and a subject.
--
-- NO "unless" gate beside the subject, where every CombatRestriction arm
-- carries one: CR 508.1c writes the clause into the rule, and CR 701.21a has no
-- counterpart -- so a gate here would be a field no rule and no card asks for.
-- An "as long as" is another matter, CR 611.3a's rather than a declaration's:
-- Guardian Beast prints one on the sentence itself, so it is `while`. Zurgo,
-- Thunder's Decree and Stilt-Man, Towering Terror instead GRANT the
-- prohibition, which is a different shape again.
--
-- Gathered LIVE from the battlefield on every read and never captured, the
-- posture all six siblings take -- so a Garland leaving the battlefield lifts
-- its prohibition with nothing to unwind, and CR 101.2's "can't" is re-asked at
-- the moment each action is attempted.
--
-- Open-half card data, classified rather than identified:
-- Parun.Engine.ObjectRestriction is the only module that may read it, and it
-- answers a set of ids.
data ObjectRestriction = MkObjectRestriction
  { -- | Which game action it forbids.
    action :: RestrictedAction.RestrictedAction,
    -- | Which permanents can't undergo it. An Affected, not a bare ObjectId,
    -- so the set is re-derived every time it is asked -- CR 611.3a's static
    -- effect is not locked in, which is exactly what Garland's set shows as
    -- control of a creature changes. The field name Parun.Types.CombatRestriction's arms
    -- spell "affected", and for its reason: this names the restricted
    -- permanents, never an object they act on.
    affected :: Affected.Affected,
    -- | CR 611.3a's "as long as" -- Guardian Beast's "as long as this creature
    -- is untapped". Nothing is the ungated prohibition;
    -- Parun.Types.AttackCost's `while`, with its polarity.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
