{-# LANGUAGE Safe #-}

module Parun.Types.ManaAccess where

import qualified Parun.Types.ManaRestriction as ManaRestriction

-- | CR 602.2: how an effect lets a player activate mana abilities of a
-- permanent they don't control (Parun.Engine.Mana.routeAccess).
data ManaAccess
  = -- | CR 106.12: only those with {T} in the cost, their mana also under this restriction.
    Tapping (Maybe ManaRestriction.ManaRestriction)
  | -- | Every one its controller could, as though the player controlled it.
    AsController
  deriving (Eq, Ord, Show)
