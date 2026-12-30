{-# LANGUAGE Safe #-}

module Parun.Types.ActivationRestriction where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.XConfinement as XConfinement

-- | CR 602.5b: one clause of an activated ability's "activate only ..." rider.
-- An ability's list of them is a conjunction.
--
-- Not Parun.Types.CastingRestriction: by CR 307.5 no arm here may consult
-- casting prohibitions.
data ActivationRestriction
  = -- | CR 602.5d / 307.5: "Activate only as a sorcery".
    SorcerySpeed
  | -- | CR 500.1: only during this step or phase, on a turn the scope admits (CR 102.1).
    DuringPhase DuringPhase.DuringPhase
  | -- | CR 102.1: only on a turn the scope admits, in any phase or step of it.
    DuringTurn TurnScope.TurnScope
  | -- | CR 508.3b: only if the activating player has been attacked this step.
    AttackedThisStep
  | -- | CR 506.8b, through CR 506.8g: only after blockers are declared, in any combat (CR 506.8c).
    AfterBlockersDeclared
  | -- | CR 506.8c, through CR 506.8g: only during a combat phase, before this step.
    DuringCombatBefore CombatStep.CombatStep
  | -- | CR 506.8a / 506.8g: only before this step first begins this turn.
    BeforeStep Phase.Phase
  | -- | CR 602.5: only if this holds.
    --
    -- Not Parun.Types.ActivatedAbility.condition, which takes the ability out
    -- of the projection: here the object still has it, and CR 613.1f's named
    -- removal can see it.
    OnlyIf Condition.Condition
  | -- | CR 602.5b: at most this many activations per game, which RiderClause.AdditionalTime raises.
    --
    -- Keyed to the OBJECT and the ability: it survives a change of controller
    -- and ends at a zone change (CR 400.7).
    TimesEver Natural.Natural
  | -- | CR 602.5b: at most this many activations each turn.
    --
    -- Keyed to the OBJECT and the ability: it survives a change of controller,
    -- and a returning permanent has a new id (CR 400.7).
    TimesEachTurn Natural.Natural
  | -- | Only over a die roll (CR 706.2) or flipped coin (CR 705.1), or while a permanent is a die.
    --
    -- (data/scenarios/coin/cr-705-1-goblin-bookie-reflips-another-player-s-won-flip.json)
    DuringThrow
  | -- | CR 602.5e's "Activate only as an instant": at priority (CR 304.5), never inside a payment.
    InstantSpeed
  | -- | CR 602.2b: the activation may be paid only with mana this names.
    SpendOnly ManaSpecification.ManaSpecification
  | -- | CR 601.2h / 602.2b: only this mana may pay the activation cost's X, and any mana the rest.
    SpendOnlyOnX XConfinement.XConfinement
  deriving (Eq, Ord, Show)
