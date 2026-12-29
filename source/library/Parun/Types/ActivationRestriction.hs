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

-- | CR 602.5: ONE clause of the "activate only ..." rider an activated ability
-- prints about itself -- CR 602.5b's "a restriction on its use".
--
-- A LIST of them on the ability (Parun.Types.ActivatedAbility.restrictions), and
-- CR 602.5 -- "A player can't begin to activate an ability that's prohibited from
-- being activated" -- is what makes the list a conjunction: every clause printed
-- must hold. The EMPTY list is the default, which leaves the ability whatever
-- window the rules already give it -- CR 117.1b's priority for one on the
-- stack, CR 605.3a's two for a mana ability -- so it needs no arm of its own.
--
-- A list rather than one total description of the window because Kongming's
-- Contraptions prints two clauses at once -- "Activate only during the declare
-- attackers step and only if you've been attacked this step" -- and a total
-- description can hold exactly one. That is the same pressure Rally the Troops
-- put on the casting side, which is a list for the same reason.
--
-- A sum type rather than a Bool apiece: no boolean blindness, and a clause that
-- names no window at all ("only once", "only once each turn") is a constructor
-- here rather than a flag on the ability.
--
-- Deliberately NOT a synonym for Parun.Types.CastingRestriction, which carries two
-- arms spelled the same way. CR 307.5's last two sentences are the reason and
-- they forbid the two READERS agreeing -- Parun.Engine.Cast must consult casting
-- prohibitions and Parun.Engine.ActivationRestriction must not. The two
-- vocabularies do not coincide either: SorcerySpeed below is a clause only an ability can print,
-- since for a spell CR 307.1 IS the window rather than a rider on it.
data ActivationRestriction
  = -- | CR 602.5d's "Activate only as a sorcery" (CR 702.6a's equip mints it,
    -- and Grinning Ignus prints the phrase itself), and every other ability that
    -- carries the same phrase.
    --
    -- CR 307.5 defines it narrowly: the player must have priority, it must be
    -- during the main phase of their turn, and the stack must be empty. Its last
    -- sentence is load-bearing and easy to get wrong -- the check must NOT consult
    -- casting prohibitions (Rule of Law, Silence). Three facts about the game
    -- state and nothing else, and every arm below is held to the same discipline.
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
  | -- | CR 102.1 alone: activatable only on a turn the scope admits, in any phase
    -- or step of it. Lavinia, Foil to Conspiracy prints the whole rider as
    -- "Activate only during an opponent's turn"; Disrupting Scepter and
    -- Gwendlyn Di Corci print the @Relative You@ half.
    --
    -- A SIBLING ARM rather than a Maybe PhaseSelector inside DuringPhase. CR
    -- 500.1's windows and CR 102.1's turn are separate facts, and an arm meaning
    -- "no window at all" is a different thing from one naming a step: an
    -- optional field makes every reader of DuringPhase rule out an absence that
    -- Parun.Types.DuringPhase deliberately has no form for on its other axis
    -- either.
    --
    -- Not expressible as DuringPhase over a "whole turn" PhaseSelector: CR 500.1
    -- breaks the turn into five phases and a PhaseSelector value names one
    -- schedule entry, so the turn as a whole is outside that type's vocabulary
    -- by construction.
    DuringTurn TurnScope.TurnScope
  | -- | "Activate only if you've been attacked this step", asked of the player
    -- activating the ability. Kongming's Contraptions prints it alongside
    -- DuringPhase, which is what made this type a list.
    --
    -- CR 506.2 (CR 507.1 where the seat count makes it a choice) settles who the
    -- defending player is, and CR 508.3b makes "attacked" a fact about a creature
    -- having been DECLARED attacking that player rather than one of their
    -- planeswalkers.
    -- Parun.Engine.Turn.attackedThisStep is the reader, shared verbatim with
    -- Parun.Types.CastingRestriction's arm of the same name: the clause is one
    -- question about the combat record, and the two gates differ in what ELSE
    -- they may read rather than in what this asks.
    AttackedThisStep
  | -- | CR 506.8b, through CR 506.8g: "Activate only during combat after
    -- blockers are declared" (Trap Runner). CR 506.8g is what makes this the
    -- same clause Parun.Types.CastingRestriction prints under this name -- "rules
    -- 506.8 and 506.8a-f apply to abilities ... just as they apply to spells" --
    -- so the two arms share Parun.Engine.Turn.afterBlockersDeclared verbatim,
    -- as AttackedThisStep above already does.
    --
    -- No TurnScope beside it, unlike DuringPhase: the printed clause names no
    -- turn, and CR 506.8c gives it every combat phase of one rather than a
    -- chosen player's, so a second axis here would be strictly narrower than the
    -- card.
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
  | -- | CR 602.5: "Activate only if [a fact about the board]" -- Barbarian
    -- Ring's "Activate only if there are seven or more cards in your
    -- graveyard". The first arm here that reads no window at all.
    --
    -- NOT Parun.Types.ActivatedAbility.condition, which is the "as long as"
    -- clause of a static ability that GRANTS the ability: that gate makes the
    -- ability absent from the projection (Parun.Engine.Projection.abilitiesGiven),
    -- while CR 602.5 prohibits activating an ability the object still has. CR
    -- 613.1f's named removal reads the abilities an object has, so the two are
    -- not interchangeable.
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
