{-# LANGUAGE Safe #-}

module Parun.Types.Affected where

import qualified Data.Set as Set
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TurnOrdinal as TurnOrdinal

-- | What a continuous effect applies to. CR 611.2c: a resolution effect's set
-- is LOCKED when it begins (TheseObjects), unless
-- Parun.Engine.Event.Carry.perpetuate re-anchors it. Every other arm is
-- DYNAMIC, re-derived each projection: a static ability's set, and a resolution
-- effect's that modifies no characteristic and no controller, or a game-start
-- action's (ObjectRef.EachAnywhere).
--
-- A StaticAbility.lingers set is the one crossing, fixed as its permanent
-- leaves
-- (docs/decisions/whether-a-lingering-static-effects-set-is-fixed-as-its-permanent-leaves.md).
data Affected
  = -- | CR 611.2c: a fixed id set, NOT a predicate.
    TheseObjects (Set.Set ObjectId.ObjectId)
  | -- | CR 613: any object matching, read each projection against the PARTIAL projection so far.
    Matching (Filter.Filter Keyword.Keyword)
  | -- | Matching without the battlefield gate: every matching OBJECT in every zone (CR 109.1).
    --
    -- Abilities and emblems too, so a card scoped to fewer kinds of thing
    -- excludes them in its Filter
    -- (data/scenarios/color/cr-114-3-a-koth-emblem-s-damage-lands-through-protection-from-the-colour-painter.json,
    -- Parun.ProjectionSpec's
    -- Maskwood Nexus pair).
    MatchingAnywhere (Filter.Filter Keyword.Keyword)
  | -- | Matching in every zone but the battlefield, the stack included.
    --
    -- Given an ordinal, only the turn's nth matching cast, on a turn the scope
    -- admits. The amount is what the Filter's EnclosingAmount compares against,
    -- read for the SOURCE at each projection (CR 611.3a).
    MatchingOffBattlefield (Filter.Filter Keyword.Keyword) (Maybe TurnOrdinal.TurnOrdinal) (Maybe Quantity.Quantity)
  | -- | CR 303.4m: the object this ability's SOURCE is attached to; EMPTY when it is unattached.
    --
    -- "Equipped creature" and "fortified land" are a typed Matching instead
    -- (CR 301.5f, 301.6), unless the ability also changes control, name or
    -- text, whose set is asked below layer 4 (CR 613.6).
    --
    -- (Parun.FilterPositionLintSpec's earlyTypedHostOffends,
    -- data/scenarios/aura's "Control Magic keeps
    -- a crewed Vehicle")
    Attached
  | -- | CR 303.4b / 303.4m: the matching objects the ENCHANTED PLAYER controls; EMPTY without one.
    AttachedPlayerControls (Filter.Filter Keyword.Keyword)
  | -- | CR 611.3d: the card the source's own permission was used for, for this long.
    PlayedThisWay Duration.Duration
  | -- | CR 303.4m: the source's host where it matches, and what the host shares the effect with.
    --
    -- The filters, in order: the source, for the host to share it
    -- (Modification.SharesBonuses); the host, for it to be affected itself; and
    -- the others, read from the HOST as source. Runtime-only: Parun.Engine.Projection
    -- writes it over a host-naming set (`sharingBonuses`), and Parun.EffectLintSpec
    -- lints the pool against it.
    SharedByHost (Filter.Filter Keyword.Keyword) (Filter.Filter Keyword.Keyword) (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)
