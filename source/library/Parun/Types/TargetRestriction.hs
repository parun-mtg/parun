{-# LANGUAGE Safe #-}

module Parun.Types.TargetRestriction where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TargetStance as TargetStance

-- | CR 115 / 101.2: one targeting prohibition that is not a keyword (Dense
-- Foliage) or, by its `stance`, CR 601.2c's converse requirement that one of
-- them be chosen (Standard Bearer). It applies outside the layer system (CR
-- 613.11).
--
-- Gathered live on every read and never captured: off the battlefield for a
-- printed one, off the affected player's rows for a resolved one.
--
-- Parametric in the affected set: a printed carrier's is a
-- Parun.Types.Affected, and Parun.Types.PlayerEffect.RestrictTargeting's
-- (Autumn's Veil) a Filter over the permanents the affected player controls.
--
-- Parun.Engine.TargetRestriction and Parun.Engine.PlayerEffect are the only
-- rules modules that may interpret it.
data TargetRestriction affected = MkTargetRestriction
  { -- | Which objects can't be targeted, re-derived every time it is asked (CR
    -- 611.3a), as Parun.Types.KeywordCostRestriction's set is.
    affected :: affected,
    -- | CR 115.1's kind of spell or ability the prohibition stops. "Spells or
    -- abilities" is one row per kind.
    kind :: StackObjectKind.StackObjectKind,
    -- | Which of those spells or abilities it stops: Karplusan Strider's "blue
    -- or black spells", @And []@ for Dense Foliage's every spell. Matched
    -- against the aiming object's projection with the RESTRICTING permanent as
    -- the filter's source, Parun.Types.AttachRestriction's `attachers` framing.
    -- Unlike CR 702.11d's hexproof from a quality it names no controller, so
    -- the Strider's own controller's blue spell is stopped too.
    aimers :: Filter.Filter Keyword.Keyword,
    -- | CR 115.1: narrows them to the spells or abilities every target
    -- requirement of which, in every mode, admits only what this Filter matches
    -- (Wall of Shadows' "spells that can target only Walls"). Nothing narrows
    -- nothing.
    --
    -- Unprinted: a resolved one (Parun.Types.PlayerEffect.RestrictTargeting),
    -- which Parun.Engine.PlayerEffect.forbidsTargeting does not read.
    -- Parun.CardSpec's "no card writes a resolved can-target-only narrowing"
    -- keeps it out of card data.
    canTargetOnly :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whether the affected objects can't be chosen, or one of them must be
    -- (Parun.Engine.Target.demandsObeyed).
    --
    -- Unprinted: a resolved requirement (Parun.Types.PlayerEffect.RestrictTargeting
    -- demanding one). Parun.CardSpec's "no card writes a resolved targeting
    -- requirement" keeps it out of card data.
    stance :: TargetStance.TargetStance
  }
  deriving (Eq, Ord, Show)
