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

-- | CR 602.5b: one clause of the "activate only ..." rider an activated ability
-- prints about itself. The ability holds a list
-- (Parun.Types.ActivatedAbility.restrictions), a conjunction; empty leaves the
-- window the rules already give it.
--
-- Not Parun.Types.CastingRestriction, though arms are spelled the same way: CR
-- 307.5 has Parun.Engine.Cast consult casting prohibitions and
-- Parun.Engine.ActivationRestriction not.
data ActivationRestriction
  = -- | CR 602.5d / 307.5: "Activate only as a sorcery". The check must not
    -- consult casting prohibitions (Rule of Law, Silence), and every arm below
    -- is held to the same discipline.
    SorcerySpeed
  | -- | CR 500.1: activatable only while the game is in this step or phase, on
    -- a turn the scope admits (CR 102.1) -- Llanowar Augur's "Activate only
    -- during your upkeep". A rider that names a turn and NO window is
    -- DuringTurn below.
    --
    -- A Parun.Types.PhaseSelector rather than a bare Parun.Types.Phase, which
    -- can never name the combat phase as a whole (Jade Statue).
    -- Parun.Engine.Turn.inWindow reads it, a containment test rather than an
    -- equality.
    DuringPhase DuringPhase.DuringPhase
  | -- | CR 102.1: activatable only on a turn the scope admits, in any phase or
    -- step of it (Lavinia, Foil to Conspiracy).
    DuringTurn TurnScope.TurnScope
  | -- | CR 508.3b: "Activate only if you've been attacked this step", asked of
    -- the player activating the ability (Kongming's Contraptions).
    AttackedThisStep
  | -- | CR 506.8b, through CR 506.8g: "Activate only during combat after
    -- blockers are declared" (Trap Runner). No TurnScope: CR 506.8c gives it
    -- every combat phase of the turn.
    AfterBlockersDeclared
  | -- | CR 506.8c, through CR 506.8g: only during a combat phase, short of this
    -- step: Save Point's "before combat damage has been dealt".
    -- Parun.Engine.Turn.duringCombatBefore is the reader, shared with
    -- Parun.Types.CastingRestriction's arm of this name.
    DuringCombatBefore CombatStep.CombatStep
  | -- | CR 506.8a / 506.8g: only before this step first begins this turn --
    -- Capricious Sorcerer's "before attackers are declared", Mana Cache's
    -- "before the end step". Parun.Engine.Turn.beforeStep is the reader.
    BeforeStep Phase.Phase
  | -- | CR 602.5: "Activate only if [a fact about the board]" (Barbarian Ring).
    --
    -- Not Parun.Types.ActivatedAbility.condition, which makes the ability
    -- absent from the projection (Parun.Engine.Projection.abilitiesGiven),
    -- while CR 602.5 prohibits activating an ability the object still has,
    -- which CR 613.1f's named removal can see.
    OnlyIf Condition.Condition
  | -- | CR 602.5b: at most this many activations ever. "Activate only once" is
    -- 1, which CR 702.177a's exhaust and CR 702.193a's power-up rewrite
    -- themselves into; a Parun.Types.RiderClause.AdditionalTime grant raises it
    -- (Wonder Man, Hollywood Hero).
    --
    -- ONCE PER GAME, not per turn, and keyed to the OBJECT, surviving a change
    -- of controller and ending at a zone change (CR 400.7):
    -- Parun.Types.Object.activatedOnce is the memory,
    -- Parun.Types.Object.newIncarnation the forgetting.
    --
    -- Per ABILITY, which is why
    -- Parun.Engine.ActivationRestriction.restrictionsOk takes one: spending one
    -- of Loot, the Pathfinder's three leaves the others. Loot's first is a MANA
    -- ability, so CR 605.3a's two windows read this arm through
    -- Parun.Types.ManaOption.
    TimesEver Natural.Natural
  | -- | CR 602.5b: at most this many activations each turn. "Activate only once
    -- each turn" (Locust Swarm) is 1, and CR 702.142a's boast and CR 702.57b's
    -- forecast rewrite themselves into it; Vampire Bats' "no more than twice
    -- each turn" is 2.
    --
    -- Its memory is Parun.Types.TurnRegisters.activatedThisTurn, which
    -- Parun.Engine.Engine.beginTurnOf clears, keyed by the OBJECT and the
    -- ability: the restriction survives a change of controller, a permanent may
    -- print it on one of two abilities, and a returning permanent has a new id
    -- (CR 400.7).
    TimesEachTurn Natural.Natural
  | -- | "Activate only any time it makes sense" (Goblin Bookie): activatable
    -- inside CR 706.2's modification of a die roll or over a coin just flipped
    -- (CR 705.1), resolving at once, or at priority while a permanent is a die
    -- (Pippa, Duchess of Dice's rulings). Parun.DiceSpec's Goblin Bookie group,
    -- the scenario coin/cr-705-1-goblin-bookie-reflips-another-player-s-won-flip
    -- and the pippa-duchess-of-dice scenarios prove it.
    DuringThrow
  | -- | CR 602.5e's "Activate only as an instant": the player must have priority
    -- (CR 304.5), so never inside a payment -- Rhystic Cave.
    InstantSpeed
  | -- | CR 602.2b: the activation may be paid only with mana this names -- Throne
    -- of Eldraine's "Spend only mana of the chosen color to activate this ability".
    SpendOnly ManaSpecification.ManaSpecification
  | -- | CR 601.2h / 602.2b: only this mana may pay the activation cost's X, and
    -- any mana the rest -- Crypt Rats' "Spend only black mana on X".
    SpendOnlyOnX XConfinement.XConfinement
  deriving (Eq, Ord, Show)
