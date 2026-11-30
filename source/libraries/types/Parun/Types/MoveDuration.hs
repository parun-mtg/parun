{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.MoveDuration where

import qualified Data.Data as Data
import qualified Parun.Types.SlotName as SlotName

-- | CR 610.3 / 610.4: the event that ends a zone change or phase-out a card
-- makes "until" something happens, printed on the effect itself rather than
-- spelled as a second ability.
--
-- The DURATION on a one-shot zone change, which is a different thing from
-- Parun.Types.Duration: that one says how long a stored CONTINUOUS effect lasts
-- (CR 611.2), where this one names the event after which rule 610.3's second
-- one-shot effect moves the object back. Two consequences ride on it, and
-- neither is expressible as a pair of triggered abilities -- CR 610.3a and CR
-- 610.3b decline the initial move outright when the event has already happened,
-- and the return is a one-shot effect rather than an ability that uses the stack.
data MoveDuration
  = -- | CR 610.3: "until [it] leaves the battlefield", of the ability's source (Glorious Protector) or of the object a slot holds (Calix, Destiny's Hand).
    UntilLeavesTheBattlefield (Maybe SlotName.SlotName)
  | -- | CR 726 (Palace Jailer): "until an opponent becomes the monarch".
    UntilAnOpponentBecomesTheMonarch
  | -- | CR 901.11 (Unyaro): "until a player planeswalks".
    UntilAPlayerPlaneswalks
  deriving (Data.Data, Eq, Ord, Show)
