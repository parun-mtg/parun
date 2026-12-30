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
-- object it is about (Object.playPermissions): CR 716.3d scopes it to one card
-- and one player, and CR 400.7 ends it as the card leaves exile. Runtime-only.
--
-- `source` is the object the granting effect came from.
-- Parun.Engine.Expiry.sweepConditional needs it: a duration whose Condition
-- counts Filter.IsSource (CR 611.2b) would otherwise silently count zero and
-- end the permission on the first sweep.
--
-- `expiry` is Expiry.Never where no duration is stated (CR 611.2a), so that
-- CR 400.7 alone ends it.
--
-- `spending` is CR 118.14's rider, scoped to this permission. It changes
-- neither the cost nor what was spent (CR 609.4b).
--
-- `alternativeCost` is CR 118.9's; Nothing means the printed cost, which it
-- replaces rather than joins.
--
-- `origin` is which rule granted it: CR 716.3d bars casting the card as an
-- Adventure under its own permission and no other
-- (data/scenarios/adventure/cr-716-3d-from-exile-the-creature-is-castable-and-the-adventure-is-not-and-it-enters.json).
data ExilePlayPermission = MkExilePlayPermission
  { player :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    expiry :: Expiry.Expiry,
    spending :: ManaSpending.ManaSpending,
    alternativeCost :: Maybe PermissionCost.PermissionCost,
    -- | CR 601.3: a condition the permission is open only while, read live; Nothing is always open.
    condition :: Maybe Condition.Condition,
    origin :: PlayPermissionOrigin.PlayPermissionOrigin,
    -- | CR 601.3 / 305.9: which of playing, casting, its Adventure half or a land play it allows.
    verb :: PermissionVerb.PermissionVerb,
    -- | CR 601.2f: the generic mana each spell cast under it costs more.
    increase :: Natural.Natural,
    -- | CR 601.2c / 601.2f: 'increase' is waived where the spell targets something this matches.
    increaseUnless :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 400.7i / 614.1d: how a land played under it enters.
    landEnters :: TapState.TapState,
    -- | CR 400.7h / 614.1d: how the permanent a spell cast under it becomes enters.
    spellEnters :: TapState.TapState,
    -- | CR 601.3: the plays left, shared by every permission of one grant; Nothing is no limit.
    budget :: Maybe PlayBudget.PlayBudget,
    -- | CR 400.7h / 613.1f: the keywords a spell cast under it has from the move on.
    keywords :: [Keyword.Keyword],
    -- | CR 400.7h: the resolving object that granted it, telling one source's grants apart.
    resolution :: Maybe ObjectId.ObjectId,
    -- | CR 601.3e: which spells may be cast under it, by the half proposed; land plays ignore it.
    matching :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)

-- | CR 601.3: the permission `player` holds from `source` that states nothing
-- but the play. Each grant writes over it what its own rule says.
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
