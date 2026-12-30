{-# LANGUAGE Safe #-}

module Parun.Types.SpeedDecrease where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 702.179: reduce a player's speed, though not below `floor` (Spikeshell Harrier).
data SpeedDecrease = MkSpeedDecrease
  { -- | Whose speed drops.
    player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    -- | The lowest speed this effect may leave, by the card's own clause; 0 where it prints none.
    floor :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
