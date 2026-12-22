{-# LANGUAGE Safe #-}

module Parun.Types.CastingPermission where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

-- | CR 113.6 / 601.3: a static permission to cast a card from a zone or under a
-- condition it normally could not. CastFromLibraryWhileSearching is Panglacial
-- Wurm's "while you're searching your library, you may cast this from your
-- library". The general "cast from the top of your library" (Garruk's Horde) is
-- a player permission rather than an object one and lives on
-- Parun.Types.PlayerEffect.CastFrom instead. Parun.Engine.Cast reads this type,
-- as a membership test per arm, and Parun.Engine.Projection folds the grants
-- into ProjectedCharacteristics.castingPermissions. Three producers: Face.castingPermissions (printed),
-- Modification.GainCastingPermission (a layer-6 grant) and
-- Parun.Engine.Keyword.castingPermissionsOf (what rule 702 gives for a keyword).
--
-- OBJECT-scoped throughout: every arm is a permission a CARD grants about
-- ITSELF. The player-scoped sibling -- a continuous effect that lets its player
-- cast any card from their graveyard (Yawgmoth's Will) -- is a different
-- carrier, and it is Parun.Types.PlayerEffect.CastFrom.
-- Parun.Engine.Cast.permitsCastFromGraveyard reads the two beside each other.
data CastingPermission
  = CastFromLibraryWhileSearching
  | -- | CR 601.3 / 113.6f: cast this card from the zone: a graveyard
    -- (Skaab Ruinator) or, by its owner, exile (Khan, Vengeful Heart). In a graveyard, using only the
    -- alternative costs a keyword of the named family offers (Tenacious
    -- Underdog's "using its blitz ability"); Nothing where the keyword granting
    -- the permission prices the cast itself, as CR 702.34a's, 702.81a's,
    -- 702.127a's, 702.133a's, 702.138a's and 702.187b's do, and where a printed
    -- or granted one admits the printed cost and its alternatives (Skaab
    -- Ruinator, Parun.Engine.PlayerEffect.mayPlayFromOwnGraveyard). The list is what a
    -- cast made under this permission pays on top of its other costs (CR 118.8):
    -- Demonic Embrace's 3 life and a discard. Another permission to cast the card
    -- owes none of it, so Parun.Engine.Cast.castWays offers it as a way of its own.
    -- So too the counters a spell cast under it enters with (CR 614.1d):
    -- Hundred-Battle Veteran's "If you do, it enters with a finality counter".
    -- The PermissionCost is what such a cast pays rather than the mana cost (CR
    -- 118.9), the list then holding the rest of that alternative cost: Squee,
    -- Dubious Monarch's {3}{R}, its list exiling four other cards.
    -- The condition, asked of the player casting it (CR 109.5), is what the
    -- permission holds under (Undead Sprinter's "if a non-Zombie creature died
    -- this turn"); Parun.Engine.PlayerEffect.permissionHolds asks it. The
    -- relation is the cast's exile rider (CR 614.1a), whose graveyard it
    -- watches as Parun.Types.CastFromZone's `exiledInstead` says: Glimpse the
    -- Cosmos's "If you cast this card this way and it would be put into your
    -- graveyard, exile it instead".
    --
    -- Those keywords' permissions come from Parun.Engine.Keyword.castingPermissionsOf,
    -- a constructor here rather than a keyword read at the gate, so
    -- Parun.Engine.Cast keeps asking "may this be cast from the graveyard?" and
    -- never "does this have flashback?".
    --
    -- Unprinted: another zone, exile beside a condition, a family, a cost, an
    -- alternative cost, counters or an exile rider, or a rider's relation other
    -- than You. Parun.Codec.CastingPermission refuses each.
    CastFrom Zone.Zone (Maybe Condition.Condition) (Maybe KeywordFamily.KeywordFamily) [CostComponent.CostComponent Keyword.Keyword] (Maybe WithCounters.WithCounters) (Maybe PermissionCost.PermissionCost) (Maybe PlayerRelation.PlayerRelation)
  | -- | CR 601.3 / 305.1: play this card from its owner's graveyard, casting
    -- it for its printed or an alternative cost (CR 118.9) or playing it as a land.
    PlayFromGraveyard
  | -- | CR 601.3c / 601.3d: cast this card as though it had flash (CR 702.8a)
    -- while the condition holds, paying the additional cost (CR 601.2f), its
    -- mana and its other components, only when the permission is used (Ghitu
    -- Fire's {2}, Molten Exhale's behold). A condition reading a keyword's
    -- optional cost (CR 702.194b) holds once that cost is declared: Quantum
    -- Reduction's teamwork. One naming a target slot is judged on the targets
    -- announced (CR 601.2c): Flash Photography. The name is the delayed ability (CR 603.7g,
    -- Face.delayedAbilities) a cast using the permission any time a sorcery
    -- couldn't have been cast (CR 307.5a) creates, Spider Climb's. The
    -- PermissionCost is what a cast using the permission pays rather than the
    -- mana cost (CR 118.9): Qasali Ambusher's "without paying its mana cost".
    CastAsThoughItHadFlash (Maybe Condition.Condition) (Maybe ManaCost.ManaCost) [CostComponent.CostComponent Keyword.Keyword] (Maybe AbilityName.AbilityName) (Maybe PermissionCost.PermissionCost)
  deriving (Eq, Ord, Show)
