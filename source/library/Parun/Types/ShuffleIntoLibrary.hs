{-# LANGUAGE Safe #-}

module Parun.Types.ShuffleIntoLibrary where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.24: shuffle the objects the ObjectRef names into a library, and
-- shuffle that library whether or not they arrived.
--
-- CR 701.24a's shuffle that moves nothing is Parun.Types.Effect's Shuffle arm.
data ShuffleIntoLibrary = MkShuffleIntoLibrary
  { -- | CR 701.24d: whose library, for a set that can be empty; Nothing is each object's owner's.
    library :: Maybe PlayerRef.PlayerRef,
    -- | The objects, moved as one event and shuffled once.
    ref :: ObjectRef.ObjectRef,
    -- | CR 400.7: where the moved objects' new incarnations are bound, for a later instruction.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
