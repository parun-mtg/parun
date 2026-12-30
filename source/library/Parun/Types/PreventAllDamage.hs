{-# LANGUAGE Safe #-}

module Parun.Types.PreventAllDamage where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RiderObligation as RiderObligation

-- | CR 615.1 / 615.3's UNBOUNDED prevention shield: over whom, of what kind,
-- for how long, and CR 615.5's additional effect riding it.

-- Parametric in the EFFECT because Parun.Types.Effect holds this record and
-- this record holds effects, so naming Effect here would need an hs-boot file.
data PreventAllDamage effect = MkPreventAllDamage
  { duration :: Duration.Duration,
    -- | The kind the shield names; Nothing takes combat and noncombat damage alike.
    kind :: Maybe DamageKind.DamageKind,
    -- | What this RESOLUTION names, swept as the effect is created; Nothing if described below.
    --
    -- A card writing both has them read together: beside DealtTo each recipient
    -- this names gets its own row, which also asks the description; beside
    -- DealtBy this names the SOURCE. A shield writing NEITHER covers EVERY
    -- recipient and must name a source (Parun.CardSpec's
    -- shieldNamingNothingOffends).
    ref :: Maybe ObjectRef.ObjectRef,
    -- | CR 611.2c's LIVE description of the objects one shared shield covers, never swept.
    --
    -- Beside DealtBy this description and @ref@ are the event's two ends;
    -- beside DealtTo it narrows each recipient @ref@ names.
    -- (data/scenarios/prevention/cr-615-1-the-shield-covers-only-the-recipients-the-card-describes.json)
    whatRecipient :: Maybe (Filter.Filter Keyword.Keyword),
    -- | The PLAYER half of that description, CR 109.5's relation, DISJOINED with @whatRecipient@.
    --
    -- One row rather than two because the rider runs per application
    -- (Parun.Engine.Resolve.Effect.preventionRuns): one source hitting you and
    -- your planeswalker at once is one
    -- (data/scenarios/damage-replacement/cr-615-5-one-creature-source-over-alice-and-her-planeswalker-is-one-rider-run.json).
    -- Read on the DealtTo side only.
    whoRecipient :: Maybe PlayerRelation.PlayerRelation,
    -- | Which SIDE of the damage event @ref@ names: the recipients, or the SOURCE ("dealt by").
    direction :: DamageDirection.DamageDirection,
    -- | CR 609.7a's "by a source of your choice", as what it must be; Nothing for no choice.
    --
    -- `Just`, the trivial `And []` included, has the shield's controller choose
    -- ONE as the effect is created, baked into
    -- Parun.Types.DamagePattern.whichSource. The Filter also goes into
    -- DamagePattern.whatSource, so CR 609.7b's recheck happens at the damage
    -- event (CR 615.9).
    --
    -- Asked only on the DealtTo side, DealtBy already naming the source.
    chosenSource :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 609.7b's property-named source, which NOBODY chooses; `And []` for any.
    --
    -- Evaluated at the damage event rather than here, which is CR 609.7b's
    -- recheck. Read on BOTH sides of @direction@, unlike @chosenSource@.
    whatSource :: Filter.Filter Keyword.Keyword,
    -- | CR 615.5's additional effect; "the damage prevented this way" is per APPLICATION, no total.
    riders :: Seq.Seq effect,
    -- | Whether @riders@ is instructed or allowed (CR 615.5, 608.2d).
    riderObligation :: RiderObligation.RiderObligation
  }
  deriving (Eq, Ord, Show)
