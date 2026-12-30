{-# LANGUAGE Safe #-}

module Parun.Types.TargetRestriction where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TargetStance as TargetStance

-- | CR 115 / 101.2: one targeting prohibition that is not a keyword or, by its
-- `stance`, CR 601.2c's converse requirement that one of them be chosen. It
-- applies outside the layer system (CR 613.11) and is gathered live on every
-- read.
--
-- `affected` is a Parun.Types.Affected on a printed carrier, and on
-- Parun.Types.PlayerEffect.RestrictTargeting a Filter over the permanents the
-- affected player controls.
data TargetRestriction affected = MkTargetRestriction
  { -- | Which objects it covers, re-derived every time it is asked (CR 611.3a).
    affected :: affected,
    -- | CR 115.1: the kind of object it stops; "spells or abilities" is one row per kind.
    kind :: StackObjectKind.StackObjectKind,
    -- | Which of those it stops, whoever controls them; the filter's source is the restrictor.
    aimers :: Filter.Filter Keyword.Keyword,
    -- | CR 115.1: only those whose every target requirement, in every mode, admits only these.
    --
    -- Unprinted: a resolved one (Parun.Types.PlayerEffect.RestrictTargeting),
    -- which Parun.Engine.PlayerEffect.forbidsTargeting does not read.
    -- Parun.CardSpec's "no card writes a resolved can-target-only narrowing"
    -- keeps it out of card data.
    canTargetOnly :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whether the affected objects can't be chosen, or one of them must be.
    --
    -- Unprinted: a resolved requirement (Parun.Types.PlayerEffect.RestrictTargeting
    -- demanding one). Parun.CardSpec's "no card writes a resolved targeting
    -- requirement" keeps it out of card data.
    stance :: TargetStance.TargetStance
  }
  deriving (Eq, Ord, Show)
