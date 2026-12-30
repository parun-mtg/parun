{-# LANGUAGE Safe #-}

module Parun.Types.MoveDuration where

import qualified Parun.Types.SlotName as SlotName

-- | CR 610.3 / 610.4: the event that ends a zone change or phase-out a card
-- makes "until" something happens. Not a Parun.Types.Duration, which says how
-- long a CONTINUOUS effect lasts (CR 611.2).
--
-- Not a pair of triggered abilities either: CR 610.3a and CR 610.3b decline the
-- initial move when the event has already happened, and the return is a
-- one-shot effect that uses no stack.
data MoveDuration
  = -- | CR 610.3: "until [it] leaves the battlefield", of the ability's source (Glorious Protector) or of the object a slot holds (Calix, Destiny's Hand).
    UntilLeavesTheBattlefield (Maybe SlotName.SlotName)
  | -- | CR 726 (Palace Jailer): "until an opponent becomes the monarch".
    UntilAnOpponentBecomesTheMonarch
  | -- | CR 901.11 (Unyaro): "until a player planeswalks", or where True, CR
    -- 901.11b's "until the game leaves this plane", the ability's source
    -- (Jace's Thuuuuunder Junction).
    UntilAPlayerPlaneswalks Bool
  deriving (Eq, Ord, Show)
