{-# LANGUAGE Safe #-}

module Parun.Types.CastingPermission where

import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.ZonePermission as ZonePermission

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
  | -- | CR 601.3 / 113.6f: cast this card from a zone, a graveyard or exile.
    --
    -- The permissions of the keywords that open a graveyard come from
    -- Parun.Engine.Keyword.castingPermissionsOf, a constructor here rather than
    -- a keyword read at the gate, so Parun.Engine.Cast keeps asking "may this be
    -- cast from the graveyard?" and never "does this have flashback?".
    CastFrom ZonePermission.ZonePermission
  | -- | CR 601.3 / 305.1: play this card from its owner's graveyard, casting
    -- it for its printed or an alternative cost (CR 118.9) or playing it as a land.
    PlayFromGraveyard
  | -- | CR 601.3c / 601.3d: cast this card as though it had flash (CR 702.8a).
    CastAsThoughItHadFlash FlashPermission.FlashPermission
  deriving (Eq, Ord, Show)
