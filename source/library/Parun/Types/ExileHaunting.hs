{-# LANGUAGE Safe #-}

module Parun.Types.ExileHaunting where

import qualified Parun.Types.SlotName as SlotName

-- | CR 702.55's haunt: exile each card in one slot, haunting the object in the other.

-- Both fields are a SlotName: a swap would compile, exile the wrong object and
-- haunt the wrong one.
data ExileHaunting = MkExileHaunting
  { card :: SlotName.SlotName,
    host :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
