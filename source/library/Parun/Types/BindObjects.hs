{-# LANGUAGE Safe #-}

module Parun.Types.BindObjects where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's BindObjects arm: the objects, the
-- slot they are bound under, and what they are picked for.
data BindObjects = MkBindObjects
  { objects :: ObjectRef.ObjectRef,
    slot :: SlotName.SlotName,
    -- | CR 608.2d: the act the objects are picked for, so one it can't be done to is not offered.
    --
    -- Nothing for a pick no act narrows:
    -- docs/decisions/whether-a-choose-then-put-offers-a-card-that-cannot-enter.md.
    act :: Maybe PickedAct.PickedAct
  }
  deriving (Eq, Ord, Show)
