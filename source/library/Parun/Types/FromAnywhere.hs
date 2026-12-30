{-# LANGUAGE Safe #-}

module Parun.Types.FromAnywhere where

import qualified Parun.Types.Reach as Reach
import qualified Parun.Types.SlotName as SlotName

-- | CR 400.7j / 731.3c: the objects a slot holds, followed to where they moved.
data FromAnywhere = MkFromAnywhere
  { slot :: SlotName.SlotName,
    -- | CR 400.7j: only an incarnation this other slot also holds (Bronze Tablet).
    among :: Maybe SlotName.SlotName,
    -- | CR 400.7j: into a public zone only, or anywhere.
    reach :: Reach.Reach
  }
  deriving (Eq, Ord, Show)
