{-# LANGUAGE Safe #-}

module Parun.Types.DungeonRoom where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.RoomIndex as RoomIndex

-- | CR 309.4: one room of a dungeon card: a name, an ability, and the arrows pointing away from it.
data DungeonRoom card = MkDungeonRoom
  { -- | CR 309.4b: the room's printed name, which a branch prompt offers as its label.
    name :: AbilityName.AbilityName,
    -- | CR 309.4c: the room's effect; the rule fixes the trigger, which Parun.Engine.Dungeon mints.
    ability :: Modal.Modal card (GrantedAbility.GrantedAbility card),
    -- | CR 309.5a: the rooms this one's arrows lead to; empty for the bottommost (CR 309.6).
    exits :: Set.Set RoomIndex.RoomIndex
  }
  deriving (Eq, Ord, Show)
