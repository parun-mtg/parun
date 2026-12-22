{-# LANGUAGE Safe #-}

module Parun.Types.CastFromZone where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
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
-- SPUN OUT rather than left as two fields on the arm, Parun.Types.GrantPlayFromExile
-- being the precedent one type over -- that grant is the other CR 601.3 permission
-- crossing owners, and it carries its scope beside its criterion the same way.
--
-- The zone reference is the whole of what lets a permission name a hand or a
-- graveyard somebody else owns (Sen Triplets). Parun.Engine.Cast.zoneCandidates
-- offers every player's copy of a per-player zone, so the OWNER conjunct is this
-- record's rather than that list's: Yawgmoth's Will writes PlayerRef.Relative You
-- and reaches no other graveyard for it, except one `asThoughYours` makes count as
-- the holder's (CR 609.4a).
--
-- The Filter reads the card's CR 613.1 view in the zone, so a continuous effect
-- changing it there widens or narrows the permission: the cast-permission
-- scenarios Liliana's minus 3 casts a Hill Giant Maskwood Nexus makes a Zombie
-- and Mystic Forge stops offering Ugin once Painter's Servant names green.
-- The LIMIT is the permission's own, which is what makes the whole record the
-- key Parun.Types.TurnRegisters.castPermissionsUsedThisTurn spends: two Assemble the
-- Players grant two budgets, and the source object beside this value is what
-- tells them apart. The VERB rides in the same key, so a Play permission's one
-- budget is spent by a land play or a cast alike (Serra Paragon).
data CastFromZone = MkCastFromZone
  { -- | CR 400.1: the zone it opens, and whose copy. Nothing where it opens
    -- only the cards outside the game (Wish), `outsideTheGame` then being
    -- True: Parun.Codec.CastFromZone refuses a permission opening neither.
    from :: Maybe InZone.InZone,
    matching :: Filter.Filter Keyword.Keyword,
    limit :: PermissionLimit.PermissionLimit,
    verb :: PermissionVerb.PermissionVerb,
    -- | CR 607.2a: the whole zone, or only the cards exiled with the source.
    pool :: PermissionPool.PermissionPool,
    -- | CR 118.8 / 601.2f: what a cast made under this permission costs "in
    -- addition to paying their other costs" (Dawnhand Dissident).
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 601.2f: the generic mana a spell cast under it costs less --
    -- Urianger Augurelt's "spells you cast this way cost {2} less to cast".
    reduction :: Natural.Natural,
    -- | CR 118.14: how mana may be spent on a spell cast under it (Tinybones,
    -- Bauble Burglar).
    spending :: ManaSpending.ManaSpending,
    -- | CR 118.9: the alternative cost a cast under it may pay rather than the
    -- card's mana cost -- Zaffai and the Tempests' "without paying its mana
    -- cost". Nothing where it states none.
    alternativeCost :: Maybe PermissionCost.PermissionCost,
    -- | CR 614.1d: the counters the permanent a spell cast under it becomes
    -- enters with (Leonardo, Sewer Samurai). Nothing where it states none.
    entersWith :: Maybe WithCounters.WithCounters,
    -- | CR 110.5b / 614.1d: how the permanent a spell cast under it becomes
    -- enters (Edgar, Master Machinist), Parun.Types.GrantPlayFromExile's
    -- `spellEnters` for a static permission.
    spellEnters :: TapState.TapState,
    -- | CR 614.1a: whose graveyard a spell cast under it is exiled instead of
    -- being put into, its owner in this relation to the caster: The Great
    -- Work's "a graveyard", Maestros Ascendancy's "your graveyard" (CR 400.3).
    -- Nothing where it states no exile rider.
    --
    -- Unprinted: any other relation ("an opponent's graveyard");
    -- Parun.Codec.CastFromZone refuses it.
    exiledInstead :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 109.5: the number `matching`'s EnclosingAmount operand compares
    -- against, read for the permission's SOURCE as Parun.Types.FreeCast's
    -- `amount` is (Maralen, Fae Ascendant). Nothing where it states none.
    amount :: Maybe Quantity.Quantity,
    -- | CR 205.1b / 400.7a: the creature types a spell cast under it has in
    -- addition to its other types, on the stack and as the permanent it
    -- becomes (The Tomb of Aclazotz's Vampire). Empty where it states none.
    creatureTypes :: Set.Set Subtype.Subtype,
    -- | CR 400.11: whether it also opens the cards `from`'s player owns outside
    -- the game (The Holodeck), or, with no `from`, the holder's own (CR
    -- 400.11a). A Bool beside `from`, Parun.Types.Search's `outsideTheGame`
    -- being the precedent: outside the game is no zone, and one budget covers
    -- both.
    outsideTheGame :: Bool,
    -- | CR 609.4 / 609.4a: whether a card it opens is played or cast as though
    -- it were in the holder's graveyard, so a permission reading "your
    -- graveyard" (flashback's) reaches it too (Shaman's Trance).
    asThoughYours :: Bool
  }
  deriving (Eq, Ord, Show)
