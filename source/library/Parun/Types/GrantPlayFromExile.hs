{-# LANGUAGE Safe #-}

module Parun.Types.GrantPlayFromExile where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.TapState as TapState

-- | The payload of Parun.Types.Effect's GrantPlayFromExile arm.
--
-- The objects are the ones `ref` names as the effect resolves. "A card exiled
-- with [this object]" reaches cards exiled later too (CR 611.2c) and is a
-- Parun.Types.CastFromZone over PermissionPool.InExiledPile
-- (Parun.EffectLintSpec's "no card grants a play over the cards").
--
-- `spending` (CR 118.14) and `alternativeCost` (CR 118.9) ride the grant, so
-- the card cast under some other permission pays its printed cost.
--
-- `player` is WHO may play (CR 601.3). "Its owner" is PlayerRef.HolderOfBound
-- Owner, which Controller does not stand in for once the effect exiled a
-- permanent somebody else controlled (CR 608.2h). A reference naming nobody, or
-- several, grants nothing: a holder per card is Parun.Types.ForEach's job.
data GrantPlayFromExile = MkGrantPlayFromExile
  { duration :: Duration.Duration,
    player :: PlayerRef.PlayerRef,
    ref :: ObjectRef.ObjectRef,
    spending :: ManaSpending.ManaSpending,
    alternativeCost :: Maybe PermissionCost.PermissionCost,
    -- | CR 601.3: a condition the permission is open only while; baked as it is granted.
    condition :: Maybe Condition.Condition,
    -- | CR 601.3 / 305.9: how a covered card may be played; Cast never lets a land be played.
    verb :: PermissionVerb.PermissionVerb,
    -- | CR 601.2f: the generic mana each spell cast under it costs more.
    increase :: Natural.Natural,
    -- | CR 601.2c / 601.2f: waives 'increase' where the spell targets a match; Nothing never does.
    increaseUnless :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 400.7i / 614.1d: how a land played under it enters.
    landEnters :: TapState.TapState,
    -- | CR 400.7h / 614.1d: how the permanent a spell cast under it becomes enters.
    spellEnters :: TapState.TapState,
    -- | CR 601.3: how many of the covered cards may be played under it; Nothing is every one.
    upTo :: Maybe PlayAllowance.PlayAllowance,
    -- | CR 400.7h / 613.1f: the keywords each spell cast under it has.
    keywords :: [Keyword.Keyword],
    -- | CR 601.3: where the covered cards must lie to be granted.
    zone :: GrantZone.GrantZone,
    -- | CR 601.3e: which spells may be cast under it; everything where the card says no quality.
    matching :: Filter.Filter Keyword.Keyword,
    -- | CR 716.3d: Adventure puts the cards on an adventure for `player`, in place of any other's.
    origin :: PlayPermissionOrigin.PlayPermissionOrigin
  }
  deriving (Eq, Ord, Show)
