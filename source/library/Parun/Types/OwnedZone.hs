{-# LANGUAGE Safe #-}

module Parun.Types.OwnedZone where

import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- | A destination zone and whose copy of it, as a trigger names one. A card
-- goes to its OWNER's zone (CR 400.3), so the owner is read off the card.
data OwnedZone = MkOwnedZone
  { zone :: Zone.Zone,
    -- | CR 400.3's owner, relative to the ability's controller; AnyPlayer when unscoped or shared.
    owner :: PlayerRelation.PlayerRelation
  }
  deriving (Eq, Ord, Show)
