{-# LANGUAGE Safe #-}

module Parun.Types.CastingRestriction where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.XConfinement as XConfinement
import qualified Parun.Types.Zone as Zone

-- | CR 601.3's PROHIBITION half -- a rule or effect that stops a player casting
-- a spell -- printed on a card about itself. ALL of a card's list of these must
-- hold.
--
-- Casing on it is casing on a RESTRICTION's classification, not on an effect's
-- identity: Parun.Engine.Cast alone may, and Parun.Engine.Cost on its payment
-- rules.
data CastingRestriction
  = -- | CR 500.1: only while the game is in the window the rider names, on a turn its scope admits.
    --
    -- (Parun.TurnSpec's "EndTheCombatPhase" group)
    DuringPhase DuringPhase.DuringPhase
  | -- | Only if the CASTING player has been attacked this step (CR 506.2, 508.1k).
    --
    -- Not where only their planeswalkers were (Eightfold Maze's ruling,
    -- 2009-10-01).
    AttackedThisStep
  | -- | CR 506.8b: only during combat after blockers are declared, in any combat phase (CR 506.8c).
    --
    -- Asked of the combat record rather than the phase, so CR 506.8f's skipped
    -- step admits the spell nowhere in that phase.
    AfterBlockersDeclared
  | -- | CR 506.8 / 506.8d: only once the turn's first combat phase has ended.
    AfterCombat
  | -- | CR 506.8 / 506.8d: only before this step first begins this turn.
    BeforeStep Phase.Phase
  | -- | CR 506.8b / 506.8c: only during a combat phase, before this step.
    --
    -- (data/scenarios/panic-is-refused-once-the-declare-blockers-step-begins.json)
    DuringCombatBefore CombatStep.CombatStep
  | -- | CR 102.1: only on a turn the scope admits, in any phase or step of it.
    DuringTurn TurnScope.TurnScope
  | -- | CR 601.3: not castable during the caster's first this-many turns of the game.
    NotDuringFirstTurns Natural.Natural
  | -- | CR 601.3: castable only if this condition holds.
    OnlyIf Condition.Condition
  | -- | CR 601.3 / 113.6f: castable from this zone and no other.
    OnlyFrom Zone.Zone
  | -- | CR 601.2h: only this mana may pay the spell's X. A payment rule, not a gate.
    SpendOnlyOnX XConfinement.XConfinement
  | -- | CR 601.2h: only this mana may be spent to cast it, at any cost. A payment rule, not a gate.
    SpendOnly ManaSpecification.ManaSpecification
  deriving (Eq, Ord, Show)
