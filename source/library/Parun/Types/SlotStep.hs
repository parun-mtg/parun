{-# LANGUAGE Safe #-}

module Parun.Types.SlotStep where

import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.SlotName as SlotName

-- | The payload of each Parun.Types.AnotherCounter arm: the slot its targets
-- are read from, and what each kind it reaches there gets (CR 122.1).
data SlotStep = MkSlotStep
  { -- | The slot the targets are read from.
    slot :: SlotName.SlotName,
    step :: KindStep.KindStep
  }
  deriving (Eq, Ord, Show)
