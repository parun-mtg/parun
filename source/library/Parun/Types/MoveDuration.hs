{-# LANGUAGE Safe #-}

module Parun.Types.MoveDuration where

import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.SlotName as SlotName

-- | CR 610.3 / 610.4: the event that ends a zone change or phase-out made
-- "until" it happens. Not a Parun.Types.Duration, which says how long a
-- continuous effect lasts (CR 611.2).
data MoveDuration
  = -- | CR 610.3: until the ability's source, or the object a slot holds, leaves the battlefield.
    UntilLeavesTheBattlefield (Maybe SlotName.SlotName)
  | -- | CR 726 (Palace Jailer): "until an opponent becomes the monarch".
    UntilAnOpponentBecomesTheMonarch
  | -- | CR 901.11: "until a player planeswalks"; where True, away from the ability's source.
    UntilAPlayerPlaneswalks Bool
  | -- | CR 706.2 (Ferris Wheel): "until you roll a 3 or less" to visit your Attractions.
    --
    -- Unprinted: any other roll, which Parun.Codec.MoveDuration refuses.
    UntilDieRolled RollTrigger.RollTrigger
  deriving (Eq, Ord, Show)
