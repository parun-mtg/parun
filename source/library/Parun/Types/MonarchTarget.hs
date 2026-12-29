{-# LANGUAGE Safe #-}

module Parun.Types.MonarchTarget where

import qualified Parun.Types.SlotName as SlotName

-- | Which player an Effect.BecomeMonarch names (CR 726.1). Not a
-- Parun.Types.PlayerRef, which may name several players, where CR 726.3 gives
-- the designation to one.
data MonarchTarget
  = -- | "you become the monarch" (Palace Jailer's ETB): the resolving controller.
    TheController
  | -- | CR 726.2: "its controller becomes the monarch" (the steal): the controller
    -- of the object bound as the ability's source (the damaging creature).
    ControllerOfSource
  | -- | "Target player becomes the monarch" (Denethor, Stone Seer): the player
    -- bound in a target slot, announced under CR 601.2c and re-checked under CR
    -- 608.2b like any other target. The first arm that reads a slot, so it is
    -- also what makes Effect.BecomeMonarch a slot-reading opcode for
    -- Parun.Engine.Resolve.Slots.slotsOf and the dataflow lint.
    InSlot SlotName.SlotName
  deriving (Eq, Ord, Show)
