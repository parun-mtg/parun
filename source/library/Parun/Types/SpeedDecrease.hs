{-# LANGUAGE Safe #-}

module Parun.Types.SpeedDecrease where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 702.179: "reduce that opponent's speed by 1. This effect can't reduce
-- their speed below 1" (Spikeshell Harrier). Not a Parun.Types.PlayerQuantity,
-- which has no floor.
data SpeedDecrease = MkSpeedDecrease
  { -- | Whose speed drops. PlayerRef.HolderOfBound is what the one producer
    -- writes -- "that opponent" is the player whose permanent the ability
    -- targeted, and CR 608.2h is what still answers once the same ability has
    -- bounced it.
    player :: PlayerRef.PlayerRef,
    -- | By how much. A Quantity like every other printed amount, though the one
    -- producer prints a literal 1.
    quantity :: Quantity.Quantity,
    -- | The lowest speed this effect may leave, the CARD's own clause: CR
    -- 702.179 sets no floor, so a card that printed none writes 0. Shadows the
    -- Prelude's `floor`, the wire format's key being the field name.
    floor :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
