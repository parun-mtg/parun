{-# LANGUAGE Safe #-}

module Parun.Types.SubtypesHeld where

import qualified Parun.Types.SlotName as SlotName

-- | CR 205.3m: the subtypes a choice is confined to, by the objects a slot holds.
data SubtypesHeld = MkSubtypesHeld
  { slot :: SlotName.SlotName,
    -- | Only those that as many of them have as have any one, a tie leaving several.
    mostCommon :: Bool
  }
  deriving (Eq, Ord, Show)
