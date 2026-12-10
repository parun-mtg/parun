{-# LANGUAGE Safe #-}

module Parun.Types.BindObjects where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's BindObjects arm: the objects, and the
-- slot they are bound under.
data BindObjects = MkBindObjects
  { objects :: ObjectRef.ObjectRef,
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
