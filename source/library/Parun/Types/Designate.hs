{-# LANGUAGE Safe #-}

module Parun.Types.Designate where

import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.60 / CR 702.112: give the slot's object this designation.
data Designate = MkDesignate
  { designation :: Designation.Designation,
    slot :: SlotName.SlotName,
    -- | CR 701.37c: the X a "monstrosity X" sets the mark WITH; Nothing for a mark with no number.
    value :: Maybe Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
