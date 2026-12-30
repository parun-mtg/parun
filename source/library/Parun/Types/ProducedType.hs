{-# LANGUAGE Safe #-}

module Parun.Types.ProducedType where

import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.SlotName as SlotName

-- | CR 106.7: which type of mana Parun.Types.Filter.CouldProduceTypeOf asks
-- whether the candidate could produce.
data ProducedType
  = -- | CR 106.1b: this type.
    OfType ManaType.ManaType
  | -- | CR 106.7: any type the object bound at this slot could produce.
    OfSlot SlotName.SlotName
  deriving (Eq, Ord, Show)
