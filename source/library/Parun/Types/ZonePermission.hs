{-# LANGUAGE Safe #-}

module Parun.Types.ZonePermission where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

-- | CR 601.3 / 113.6f: the zone a card may itself be cast from, and what a cast
-- made under the permission needs, pays and does.
--
-- Unprinted: another zone than a graveyard or exile, exile beside a condition,
-- a family, a cost, an alternative cost, counters or an exile rider, or a
-- rider's relation other than You. Parun.Codec.ZonePermission refuses each.
-- Parun.Engine.Keyword mints two of them: flashforward's exile and spellmorph's
-- battlefield, each beside its own family.
data ZonePermission = MkZonePermission
  { -- | A graveyard or, by its owner, exile.
    from :: Zone.Zone,
    -- | What the permission holds under, asked of the player casting the card (CR 109.5).
    condition :: Maybe Condition.Condition,
    -- | The family whose keyword offers the only alternative costs usable.
    --
    -- Nothing where the keyword granting the permission prices the cast itself,
    -- or where the printed cost and its alternatives are admitted.
    using :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 118.8: what a cast under this permission pays on top; one under another owes none of it.
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 614.1d: the counters a spell cast under it enters with.
    entersWith :: Maybe WithCounters.WithCounters,
    -- | CR 118.9: what such a cast pays rather than the mana cost, beside `additionalCosts`.
    alternativeCost :: Maybe PermissionCost.PermissionCost,
    -- | CR 614.1a: whose graveyard the cast's exile rider watches; Nothing for no rider.
    exiledInstead :: Maybe PlayerRelation.PlayerRelation
  }
  deriving (Eq, Ord, Show)

-- | The permission stating nothing but its zone.
plain :: Zone.Zone -> ZonePermission
plain zone =
  MkZonePermission
    { from = zone,
      condition = Nothing,
      using = Nothing,
      additionalCosts = [],
      entersWith = Nothing,
      alternativeCost = Nothing,
      exiledInstead = Nothing
    }
