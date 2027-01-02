{-# LANGUAGE Safe #-}

module Parun.Types.CastFromZone where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.WithCounters as WithCounters

-- | The payload of Parun.Types.PlayerEffect's CastFrom arm: whose copy of which
-- zone the permission opens, which cards in it it covers, and how often it may
-- be used.
--
-- Parun.Engine.Cast.zoneCandidates offers every player's copy of a per-player
-- zone, so the OWNER conjunct is this record's.
--
-- The Filter reads the card's CR 613.1 view in the zone. The whole record is
-- the key Parun.Types.TurnRegisters.castPermissionsUsedThisTurn spends, beside
-- the source object, so two sources grant two budgets, and a land play or a
-- cast spends a Play permission's one.
data CastFromZone = MkCastFromZone
  { -- | CR 400.1: the zone it opens, and whose copy; Nothing where only `outsideTheGame` is opened.
    --
    -- Parun.Codec.CastFromZone refuses a permission opening neither.
    from :: Maybe InZone.InZone,
    matching :: Filter.Filter Keyword.Keyword,
    limit :: PermissionLimit.PermissionLimit,
    verb :: PermissionVerb.PermissionVerb,
    -- | CR 607.2a: the whole zone, or only the cards exiled with the source.
    pool :: PermissionPool.PermissionPool,
    -- | CR 118.8 / 601.2f: the additional costs of a cast made under this permission.
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 601.2f: the generic mana a spell cast under it costs less.
    reduction :: Natural.Natural,
    -- | CR 118.14: how mana may be spent on a spell cast under it.
    spending :: ManaSpending.ManaSpending,
    -- | CR 118.9: the alternative cost a cast under it may pay; Nothing where it states none.
    alternativeCost :: Maybe PermissionCost.PermissionCost,
    -- | CR 614.1d: the counters the permanent a spell cast under it becomes enters with, if any.
    entersWith :: Maybe WithCounters.WithCounters,
    -- | CR 110.5b / 614.1d: how the permanent a spell cast under it becomes enters.
    spellEnters :: TapState.TapState,
    -- | CR 614.1a: exiled instead of put into the graveyard of an owner so related to the caster.
    --
    -- Unprinted: any other relation ("an opponent's graveyard");
    -- Parun.Codec.CastFromZone refuses it.
    exiledInstead :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 109.5: what `matching`'s EnclosingAmount compares to, read for the permission's SOURCE.
    amount :: Maybe Quantity.Quantity,
    -- | CR 205.1b / 400.7a: the creature types it adds to a spell cast under it and its permanent.
    creatureTypes :: Set.Set Subtype.Subtype,
    -- | CR 400.11: whether it also opens the cards `from`'s player owns outside the game.
    --
    -- With no `from`, the holder's own (CR 400.11a). One budget covers both.
    outsideTheGame :: Bool,
    -- | CR 609.4 / 609.4a: whether a card it opens is played as though in the holder's graveyard.
    --
    -- A permission reading "your graveyard", flashback's included, then reaches
    -- it too.
    asThoughYours :: Bool,
    -- | CR 601.2h: the only mana that may pay for a spell cast under it; Nothing for any.
    --
    -- Unprinted: the color chosen for the source, which
    -- Parun.Codec.CastFromZone refuses.
    spendOnly :: Maybe ManaSpecification.ManaSpecification,
    -- | CR 903.11: whether `outsideTheGame` also reaches into a Commander game, the card saying so.
    intoCommanderGames :: Bool
  }
  deriving (Eq, Ord, Show)
