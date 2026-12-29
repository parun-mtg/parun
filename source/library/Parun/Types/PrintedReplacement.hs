{-# LANGUAGE Safe #-}

module Parun.Types.PrintedReplacement where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Zone as Zone

-- | CR 604.2: one replacement effect a permanent's static ability creates, plus
-- the "as long as" clause gating it. Parun.Types.Face lists these; the floating
-- twin a resolution installs is Parun.Types.Replace, and the one the CR 616.1 loop
-- carries is Parun.Types.ActiveReplacement.
--
-- A wrapper rather than a field on each Parun.Types.ReplacementEffect arm, because
-- the clause gates the ABILITY: CR 604.2 states one rule for every continuous
-- effect a static ability creates, and nothing about it is particular to the event
-- class the effect intercepts.
--
-- Parametric in the EFFECT and the ABILITY, passing Parun.Types.ReplacementEffect's
-- parameters through for the reason Parun.Types.DamageR gives.
data PrintedReplacement card ability effect = MkPrintedReplacement
  { -- | CR 611.3a: the ability's "as long as" clause -- Jared Carthalion, True
    -- Heir's "while you're the monarch" -- or Nothing for one that functions
    -- wherever CR 604.2 leaves it functioning. It narrows what `functionsFrom`
    -- below gathers.
    --
    -- Asked when the event would happen, never latched (CR 604.1).
    -- Parun.Engine.Projection.replacementsOf asks it against
    -- Parun.Engine.Projection.boardAsEntering, the live board minus every
    -- permanent that is materialized but not entered while an entry loop runs
    -- (CR 614.12a).
    --
    -- Parun.Types.Replace's twin reads the same board, but its row bakes the
    -- controller CR 109.5's "you" names, where this one reads it live.
    condition :: Maybe Condition.Condition,
    effect :: ReplacementEffect.ReplacementEffect card ability effect,
    -- | CR 113.6b: the zones this row STATES its ability functions in -- Nexus of
    -- Fate's "would be put into a graveyard from anywhere" -- and empty for a row
    -- that states none, which is every other producer in the pool.
    --
    -- Structural rather than a Condition, for the reason
    -- Parun.Types.StaticAbility.functionsFrom is: CR 113.6 decides which zone's
    -- walk gathers a row at all, BEFORE the "as long as" clause (CR 611.3a) is
    -- asked of anything, so a zone written as a condition could narrow a gather
    -- but never widen one. Empty leaves CR 113.6's own defaults standing -- the
    -- battlefield for a permanent, the command zone for an emblem (CR 113.6p /
    -- 114.4) -- and CR 113.6b's "only" is why a stated set REPLACES those
    -- defaults rather than adding to them.
    --
    -- The reader is Parun.Engine.Projection.replacementsAffecting, which asks the
    -- set with its default folded in on the battlefield and in the command zone,
    -- and asks the bare set in the four zones no default reaches.
    functionsFrom :: Set.Set Zone.Zone,
    -- | The name another clause of the SAME card uses to refer to the static
    -- ability this replacement effect comes from, or Nothing for one nothing
    -- refers to, which is nearly all of them.
    --
    -- The same REFERENCE Parun.Types.ActivatedAbility.name is, read by the same
    -- CR 613.1f removal (Modification.LoseNamedAbility) and carrying that field's
    -- reasoning whole: not an identity, so two abilities may share a name and a
    -- removal naming it takes both. Glittering Lion is the producer -- its "{3}:
    -- Until end of turn, this creature loses 'Prevent all damage that would be
    -- dealt to this creature.'" names a PREVENTION ability, which CR 614.1 /
    -- 615.1 make a static ability's continuous effect rather than an activated or
    -- triggered one.
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
