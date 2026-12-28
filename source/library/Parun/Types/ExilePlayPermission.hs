{-# LANGUAGE Safe #-}

module Parun.Types.ExilePlayPermission where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayBudget as PlayBudget
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TapState as TapState

-- | CR 601.3: "a player can begin to cast a spell only if a rule or effect
-- allows that player to cast it" -- one such effect's permission, held on the
-- object it is about (Object.playPermissions) rather than in a list on the
-- game.
--
-- Object-borne: CR 716.3d scopes a permission to one card and one player, and CR
-- 400.7 ends it as the card leaves exile.
--
-- `player` is whom it is for, baked in as it is granted.
--
-- `source` is the object the granting effect came from, and it is load-bearing
-- rather than bookkeeping: Parun.Engine.Expiry.sweepConditional evaluates an
-- Expiry.While through Filter.contextFor (Just player) (Just source), so a
-- duration whose Condition counts Filter.IsSource -- which is exactly how CR
-- 611.2b's "for as long as you control this creature" is spelled -- has nothing
-- to resolve against without it and would silently count zero, ending the
-- permission on the first sweep. ContinuousEffect.source and
-- ActivePlayerEffect.source are stored for the same reason.
--
-- `expiry` is CR 611.2a's stated duration, armed by Parun.Engine.Expiry.arm.
-- Expiry.Never is that rule's default for a permission that states none -- CR
-- 716.3d's Adventure permission takes it, and CR 400.7 rather than a sweep is
-- what ends that one.
--
-- `spending` is CR 118.14's rider, scoped by that rule to this permission, so it
-- expires with it. It changes neither the cost nor what was spent (CR 609.4b).
--
-- `alternativeCost` is CR 118.9's alternative cost said of the cards this
-- permission covers, printed in the same sentence as the permission itself
-- (Parun.Types.PermissionCost has the arms). Nothing means the permission states
-- no cost and the card is cast for its printed one.
--
-- It rides the permission rather than the exiled card for CR 118.14's scoping
-- reason one field up: the cost belongs to the effect that granted the play, so
-- the same card played under some other permission pays its printed cost.
-- Parun.Engine.Cost.candidateCostsGiven's exile arm is the one reader, and it
-- REPLACES the printed cost there rather than joining it, since this permission
-- is the only thing making the cast legal at all.
--
-- `origin` is which rule granted this permission, and CR 716.3d's closing clause
-- is the one place it is read: "it can't be cast as an Adventure this way,
-- ALTHOUGH OTHER EFFECTS that allow a player to cast it may allow a player to
-- cast it as an Adventure". Without it the Adventure exclusion narrows every
-- permission this field can hold, where the rule scopes it to 716.3d's own --
-- Parun.Engine.Cast.heldAdmits -- the helper permitsCastFromExile calls in
-- its Adventure conjunct -- is the only reader, and Parun.CastSpec's
-- "CR 716.3d another effect's permission allows the Adventure half" against
-- data/scenarios/adventure/'s cr-716-3d-from-exile scenario is the pair that
-- proves it.
--
-- Runtime-only: a permission is written by a resolution and never printed on a
-- card. Object is the only thing that holds one.
data ExilePlayPermission = MkExilePlayPermission
  { player :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    expiry :: Expiry.Expiry,
    spending :: ManaSpending.ManaSpending,
    alternativeCost :: Maybe PermissionCost.PermissionCost,
    -- | CR 601.3: a condition the permission is open only while, read live --
    -- Hama, the Bloodbender's "during your turn". Nothing is always open.
    condition :: Maybe Condition.Condition,
    origin :: PlayPermissionOrigin.PlayPermissionOrigin,
    -- | CR 601.3 / 305.9: whether the permission also lets the land it lies
    -- on be played (Play), only lets a spell be cast (Cast), only lets its
    -- Adventure half be cast (CastAsAdventure), or only lets it be played as
    -- a land (PlayLand). Read by
    -- Parun.Engine.Cast.permitsLandPlayUnderPermission and
    -- Parun.Engine.Cast.verbAdmits.
    verb :: PermissionVerb.PermissionVerb,
    -- | CR 601.2f: the generic mana each spell cast under it costs more --
    -- Lightstall Inquisitor\'s "each spell cast this way costs {1} more".
    increase :: Natural.Natural,
    -- | CR 601.2c / 601.2f: 'increase' is waived where the spell targets
    -- something this matches -- Mavinda, Students\' Advocate\'s "if that spell
    -- doesn\'t target a creature you control". Nothing never waives it. Read
    -- by Parun.Engine.Cost.permissionCostChanges.
    increaseUnless :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 400.7i / 614.1d: how a land played under it enters -- Lightstall
    -- Inquisitor\'s "each land played this way enters tapped".
    landEnters :: TapState.TapState,
    -- | CR 400.7h / 614.1d: how the permanent a spell cast under it becomes
    -- enters -- Kaldring, the Rimestaff\'s "if you do, it enters tapped".
    spellEnters :: TapState.TapState,
    -- | CR 601.3: the plays left among the cards one grant covers, shared by
    -- each of their permissions -- March of Reckless Joy\'s "up to two of
    -- those cards". Nothing is no limit. Spent by
    -- Parun.Engine.Cast.spendPlayBudget.
    budget :: Maybe PlayBudget.PlayBudget,
    -- | CR 400.7h / 613.1f: the keywords a spell cast under it has from the
    -- move on, stamped by Parun.Engine.Cast.castGrantsOf -- Durnan of the
    -- Yawning Portal\'s "that spell has undaunted".
    keywords :: [Keyword.Keyword],
    -- | CR 400.7h: the resolving spell or ability whose effect granted it,
    -- telling one activation's grant from another's by the same source;
    -- Nothing for a grant no resolution made. Read by
    -- Parun.Engine.Cast.followIntoSpell.
    resolution :: Maybe ObjectId.ObjectId,
    -- | CR 601.3e: which spells may be cast under it, judged on the half
    -- proposed -- Chandra, Hope\'s Beacon\'s "an instant or sorcery spell". Read by
    -- Parun.Engine.Cast.heldAdmits; a land play asks nothing of it.
    matching :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)

-- | CR 601.3: the permission `player` holds from `source` that states nothing
-- but the play -- no duration (CR 611.2a), no rider (CR 118.14), no cost (CR
-- 118.9), no condition, increase, entry, budget, keyword, resolution or quality.
-- Each grant writes over it what its own rule says.
defaultValue :: PlayerId.PlayerId -> ObjectId.ObjectId -> ExilePlayPermission
defaultValue p s =
  MkExilePlayPermission
    { player = p,
      source = s,
      expiry = Expiry.Never,
      spending = ManaSpending.AsProduced,
      alternativeCost = Nothing,
      condition = Nothing,
      origin = PlayPermissionOrigin.Granted,
      verb = PermissionVerb.Play,
      increase = 0,
      increaseUnless = Nothing,
      landEnters = TapState.Untapped,
      spellEnters = TapState.Untapped,
      budget = Nothing,
      keywords = [],
      resolution = Nothing,
      matching = Filter.And []
    }
