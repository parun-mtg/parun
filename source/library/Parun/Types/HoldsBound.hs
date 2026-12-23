{-# LANGUAGE Safe #-}

module Parun.Types.HoldsBound where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Filter's HoldsBoundAtLeast arm: how many of a
-- slot's objects a player must hold (CR 108.3 / 108.4). Parametric in the
-- filter, which Parun.Types.Filter supplies.
data HoldsBound nested = MkHoldsBound
  { -- | Whether the player is to own or to control them.
    holder :: Holder.Holder,
    -- | Which incarnation of each object is read (CR 608.2h).
    reading :: BoundReading.BoundReading,
    -- | The fewest that will do.
    atLeast :: Natural.Natural,
    -- | The slot binding the objects.
    slot :: SlotName.SlotName,
    -- | Which of the slot's objects count.
    filter :: nested
  }
  deriving (Eq, Ord, Show)
