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

-- | The payload of Parun.Types.CastingPermission's CastFrom arm: the zone a
-- card may itself be cast from (CR 601.3 / 113.6f), and what a cast made under
-- the permission needs, pays and does.
--
-- Unprinted: another zone than a graveyard or exile, exile beside a condition,
-- a family, a cost, an alternative cost, counters or an exile rider, or a
-- rider's relation other than You. Parun.Codec.ZonePermission refuses each.
data ZonePermission = MkZonePermission
  { -- | A graveyard (Skaab Ruinator) or, by its owner, exile (Khan, Vengeful
    -- Heart).
    from :: Zone.Zone,
    -- | What the permission holds under, asked of the player casting the card
    -- (CR 109.5): Undead Sprinter's "if a non-Zombie creature died this turn".
    -- Parun.Engine.PlayerEffect.permissionHolds asks it.
    condition :: Maybe Condition.Condition,
    -- | In a graveyard, the family whose keyword offers the only alternative
    -- costs usable (Tenacious Underdog's "using its blitz ability"). Nothing
    -- where the keyword granting the permission prices the cast itself, as CR
    -- 702.34a's, 702.81a's, 702.127a's, 702.133a's, 702.138a's and 702.187b's
    -- do, and where a printed or granted one admits the printed cost and its
    -- alternatives (Skaab Ruinator,
    -- Parun.Engine.PlayerEffect.mayPlayFromOwnGraveyard).
    using :: Maybe KeywordFamily.KeywordFamily,
    -- | What a cast made under this permission pays on top of its other costs
    -- (CR 118.8): Demonic Embrace's 3 life and a discard. Another permission to
    -- cast the card owes none of it, so Parun.Engine.Cast.castWays offers it as
    -- a way of its own.
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | The counters a spell cast under it enters with (CR 614.1d):
    -- Hundred-Battle Veteran's "If you do, it enters with a finality counter".
    entersWith :: Maybe WithCounters.WithCounters,
    -- | What such a cast pays rather than the mana cost (CR 118.9),
    -- `additionalCosts` then holding the rest of that alternative cost: Squee,
    -- Dubious Monarch's {3}{R}, its list exiling four other cards.
    alternativeCost :: Maybe PermissionCost.PermissionCost,
    -- | The cast's exile rider (CR 614.1a), whose graveyard it watches as
    -- Parun.Types.CastFromZone's `exiledInstead` says: Glimpse the Cosmos's "If
    -- you cast this card this way and it would be put into your graveyard,
    -- exile it instead".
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
