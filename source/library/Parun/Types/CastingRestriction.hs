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

-- | CR 601.3's PROHIBITION half -- a rule or effect that stops a player casting a
-- spell -- printed on a card about itself (Rally the Troops).
--
-- The exact mirror of Parun.Types.CastingPermission, and deliberately not a member
-- of it: a permission ALLOWS a cast the rules would refuse (Panglacial Wurm from
-- a library, flashback from a graveyard), and a restriction WITHHOLDS one the
-- rules would otherwise allow. Collapsing CR 601.3's two independent halves into
-- one list would leave Parun.Engine.Cast unable to say which half an arm belongs
-- to.
--
-- A LIST of these on a card, ALL of which must hold: the printed templates join
-- their clauses with "and only if", and the rule's "no ... prohibits" is a
-- conjunction over every prohibition in force.
--
-- Open-half card data, classified rather than identified: Parun.Engine.Cast is the
-- only module that may case on it, and Parun.Engine.Cost on its payment rules. Casing here is casing on a RESTRICTION's
-- classification, not on an effect's identity.
data CastingRestriction
  = -- | CR 500.1: castable only while the game is in the window the rider
    -- names, on a turn its scope admits: Rally the Troops' "only during the
    -- declare attackers step", Necrologia's "only during your end step".
    -- Parun.Types.ActivationRestriction's arm of this name carries the same
    -- bundle.
    --
    -- Parun.TurnSpec's "EndTheCombatPhase" group asserts both directions of the
    -- PhaseSelector.CombatPhase rider on one board (Mandate of Peace).
    DuringPhase DuringPhase.DuringPhase
  | -- | "And only if you've been attacked this step" -- Rally the Troops,
    -- beside its declare attackers window. A question about the combat record
    -- asked of the CASTING player (CR 506.2, 508.1k),
    -- Parun.Engine.Turn.attackedThisStep's: a creature needs to have attacked
    -- YOU (Eightfold Maze's ruling). Parun.Types.ActivationRestriction has the
    -- same arm.
    --
    -- data/cards/synthetic-belated-rally.json is the one card without the step
    -- clause beside it, which is what lets a test tell CR 500.1's step from the
    -- combat phase.
    AttackedThisStep
  | -- | CR 506.8b: "Cast this spell only during combat after blockers are
    -- declared" (Curtain of Light): from the declare blockers step to the end
    -- of the combat phase, a window no Parun.Types.PhaseSelector names.
    --
    -- Parun.Engine.Turn.afterBlockersDeclared asks the combat record rather
    -- than the phase, so CR 506.8f's skipped step admits the spell nowhere in
    -- that phase, and every combat phase of the turn has its own window (CR
    -- 506.8c). Parun.Types.ActivationRestriction's arm of this name shares it
    -- (CR 506.8g).
    --
    -- NULLARY, rather than an after half beside BeforeStep below, which lacks
    -- CR 506.8c's every-combat reading.
    AfterBlockersDeclared
  | -- | CR 506.8 / 506.8d: "Cast this spell only after combat" (Jabari's
    -- Influence): once the turn's first combat phase has ended. Nullary
    -- rather than an after half of BeforeStep below, whose point is a step's
    -- BEGINNING; this one is a phase's END, which no Phase names. Reader:
    -- Parun.Engine.Turn.afterCombat.
    AfterCombat
  | -- | CR 506.8 / 506.8d: "Cast this spell only before [the step]" -- Blood
    -- Frenzy's "before the combat damage step". The mirror of
    -- Parun.Types.ActivationRestriction's arm of this name (CR 506.8g), sharing
    -- Parun.Engine.Turn.beforeStep as its reader.
    BeforeStep Phase.Phase
  | -- | CR 506.8b / 506.8c: only during a combat phase, short of this step:
    -- Panic's "during combat before blockers are declared". Reader:
    -- Parun.Engine.Turn.duringCombatBefore. Proved by data/scenarios' "Panic:
    -- the window is shut from the declare blockers step on" case.
    DuringCombatBefore CombatStep.CombatStep
  | -- | CR 102.1: castable only on a turn the scope admits, in any phase or
    -- step of it -- Siren's Call's "during an opponent's turn". The mirror of
    -- Parun.Types.ActivationRestriction's arm of this name.
    DuringTurn TurnScope.TurnScope
  | -- | CR 601.3: not castable during the caster's first this-many turns of the
    -- game -- Serra Avenger's "your first, second, or third turns" is 3.
    NotDuringFirstTurns Natural.Natural
  | -- | CR 601.3: castable only if this condition holds (Illusory Angel).
    OnlyIf Condition.Condition
  | -- | CR 601.3 / 113.6f: castable from this zone and no other (Haakon,
    -- Stromgald Scourge's graveyard).
    OnlyFrom Zone.Zone
  | -- | CR 601.2h: only this mana may pay the spell's X -- Consume Spirit's
    -- "Spend only black mana on X", Emblazoned Golem's colored mana of distinct
    -- colors. A payment rule, not a gate: Parun.Engine.Cost.confineX reads it.
    SpendOnlyOnX XConfinement.XConfinement
  | -- | CR 601.2h: only this mana may be spent to cast the spell, whichever cost
    -- is paid -- Myr Superion's "mana produced by creatures". The mirror of
    -- Parun.Types.ActivationRestriction's arm of this name. A payment rule, not
    -- a gate: Parun.Engine.Cost.withSpendRules reads it.
    SpendOnly ManaSpecification.ManaSpecification
  deriving (Eq, Ord, Show)
