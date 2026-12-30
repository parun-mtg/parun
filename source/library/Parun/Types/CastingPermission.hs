{-# LANGUAGE Safe #-}

module Parun.Types.CastingPermission where

import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.ZonePermission as ZonePermission

-- | CR 113.6 / 601.3: a permission a CARD grants about ITSELF, to be cast from
-- a zone or under a condition it normally could not: printed, granted by
-- Modification.GainCastingPermission, or given by a keyword
-- (Parun.Engine.Keyword.castingPermissionsOf).
data CastingPermission
  = CastFromLibraryWhileSearching
  | -- | CR 601.3 / 113.6f: cast this card from a zone, a graveyard or exile.
    --
    -- Keywords that open a graveyard mint this, so that Parun.Engine.Cast never
    -- asks "does this have flashback?".
    CastFrom ZonePermission.ZonePermission
  | -- | CR 601.3 / 305.1: play this card from its owner's graveyard, cast (CR 118.9) or as a land.
    PlayFromGraveyard
  | -- | CR 601.3c / 601.3d: cast this card as though it had flash (CR 702.8a).
    CastAsThoughItHadFlash FlashPermission.FlashPermission
  deriving (Eq, Ord, Show)
