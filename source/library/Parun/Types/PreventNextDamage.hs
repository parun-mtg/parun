{-# LANGUAGE Safe #-}

module Parun.Types.PreventNextDamage where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity

-- | CR 615.7's prevention SHIELD: over whom, of what kind, how much, for how
-- long, and CR 615.5's additional effect riding it.

-- Parametric in the EFFECT because Parun.Types.Effect holds this record and
-- this record holds effects, so naming Effect here would need an hs-boot file.
data PreventNextDamage effect = MkPreventNextDamage
  { duration :: Duration.Duration,
    -- | The kind the shield names; Nothing takes combat and noncombat damage alike.
    kind :: Maybe DamageKind.DamageKind,
    -- | The recipients this RESOLUTION names, one CR 615.7 shield each; Nothing if described below.
    --
    -- A card writing both is read as the description alone. A shield writing
    -- NEITHER surrounds nothing (CR 615.1) and installs no row, which
    -- Parun.CardSpec's shieldNamingNothingOffends rejects.
    ref :: Maybe ObjectRef.ObjectRef,
    -- | CR 611.2c's live description of what one shared shield covers, later arrivals included.
    --
    -- One shield over the whole description (CR 615.7), unlike CR 615.11's
    -- per-creature shields.
    whatRecipient :: Maybe (Filter.Filter Keyword.Keyword),
    -- | The PLAYER half of that description, CR 109.5's relation, DISJOINED with it on the one row.
    whoRecipient :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 609.7a's "by a source of your choice", as what it must be; Nothing for no choice.
    --
    -- `Just`, the trivial `And []` included, has the shield's controller choose
    -- ONE as the effect is created, baked into
    -- Parun.Types.DamagePattern.whichSource. The Filter also goes into
    -- DamagePattern.whatSource, so CR 609.7b's recheck happens at the damage
    -- event (CR 615.9).
    chosenSource :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 609.7b's property-named source, which nobody chooses; `And []` for any.
    --
    -- One naming its granter (Binding.grantingPermanent) is baked to that
    -- object's id.
    whatSource :: Filter.Filter Keyword.Keyword,
    quantity :: Quantity.Quantity,
    -- | CR 615.5's additional effect; empty if none, or if its clause waits for a delayed trigger.
    riders :: Seq.Seq effect
  }
  deriving (Eq, Ord, Show)
