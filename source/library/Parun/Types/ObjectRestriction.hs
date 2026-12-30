{-# LANGUAGE Safe #-}

module Parun.Types.ObjectRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.RestrictedAction as RestrictedAction

-- | CR 101.2: one printed OBJECT PROHIBITION -- an effect saying a permanent
-- can't undergo one game action, a cost calling for that action included (CR
-- 118.3). Garland, Royal Kidnapper's "can't be sacrificed" (CR 701.21a) is one.
--
-- NOT a Parun.Types.Modification: every arm of that type is a CHARACTERISTIC
-- change computed inside CR 613's layers, where CR 613.11 puts this among the
-- effects that change game rules.
--
-- NO "unless" gate beside the subject, where every CombatRestriction arm
-- carries one: CR 508.1c writes that clause into the rule, and CR 701.21a has
-- no counterpart. Guardian Beast's "as long as" is CR 611.3a's, so it is
-- `while`.
--
-- Gathered LIVE from the battlefield on every read and never captured, so a
-- Garland leaving the battlefield lifts its prohibition with nothing to unwind.
--
-- Open-half card data, classified rather than identified:
-- Parun.Engine.ObjectRestriction is the only rules module that may interpret
-- it, and it answers a set of ids.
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
