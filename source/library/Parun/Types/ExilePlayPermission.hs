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

-- | CR 601.3: one effect's permission to cast or play a card, held on the
-- object it is about (Object.playPermissions) rather than in a list on the
-- game: CR 716.3d scopes a permission to one card and one player, and CR 400.7
-- ends it as the card leaves exile.
--
-- `player` is whom it is for, baked in as it is granted.
--
-- `source` is the object the granting effect came from.
-- Parun.Engine.Expiry.sweepConditional needs it: a duration whose Condition
-- counts Filter.IsSource (CR 611.2b's "for as long as you control this
-- creature") would otherwise silently count zero and end the permission on the
-- first sweep.
--
-- `expiry` is CR 611.2a's stated duration, armed by Parun.Engine.Expiry.arm;
-- Expiry.Never where none is stated, CR 716.3d's own, which CR 400.7 ends.
--
-- `spending` is CR 118.14's rider, scoped by that rule to this permission, so
-- it expires with it. It changes neither the cost nor what was spent (CR
-- 609.4b).
--
-- `alternativeCost` is CR 118.9's alternative cost said of the cards this
-- permission covers (Parun.Types.PermissionCost); Nothing means the printed
-- one. It rides the permission, so the same card played under another
-- permission pays its printed cost. Parun.Engine.Cost.candidateCostsGiven's
-- exile arm REPLACES the printed cost with it rather than joining it.
--
-- `origin` is which rule granted this permission: CR 716.3d bars casting the
-- card as an Adventure under its own permission and no other
-- (Parun.Engine.Cast.heldAdmits). data/scenarios/adventure's "CR 716.3d from
-- exile the creature is castable and the Adventure is not" case proves the bar.
--
-- Runtime-only: a permission is written by a resolution and never printed on a
-- card.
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
