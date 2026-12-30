{-# LANGUAGE Safe #-}

module Parun.Types.EntryAttack where

import qualified Parun.Types.SlotName as SlotName

-- | What a creature put onto the battlefield attacking is attacking (CR 508.4).
data EntryAttack
  = -- | CR 508.4: its controller chooses as it enters.
    Chosen
  | -- | CR 508.4: whatever the object in the slot was attacking (CR 702.49c).
    SameAs SlotName.SlotName
  | -- | CR 702.116a: its controller chooses among the slot's player and what is theirs (CR 508.4).
    UnderPlayer SlotName.SlotName
  | -- | CR 508.4: the player in the slot, and nothing else of theirs.
    ThatPlayer SlotName.SlotName
  deriving (Eq, Ord, Show)
