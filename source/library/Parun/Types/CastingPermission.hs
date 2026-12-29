{-# LANGUAGE Safe #-}

module Parun.Types.CastingPermission where

import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.ZonePermission as ZonePermission

-- | CR 113.6 / 601.3: a permission a CARD grants about ITSELF, to be cast from
-- a zone or under a condition it normally could not
-- (CastFromLibraryWhileSearching is Panglacial Wurm's). Printed, granted by
-- Modification.GainCastingPermission, or given by a keyword
-- (Parun.Engine.Keyword.castingPermissionsOf); Parun.Engine.Projection folds
-- them.
--
-- The player-scoped sibling, letting its player cast any card from their
-- graveyard (Yawgmoth's Will) or off their library (Garruk's Horde), is
-- Parun.Types.PlayerEffect.CastFrom.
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
