{-# LANGUAGE Safe #-}

module Parun.Types.DamageDirection where

-- | Which SIDE of a damage event (CR 120.1) is asked about: the permanent or
-- player the damage is dealt TO, or the object that deals it. A card printing
-- both (Dovin, Hand of Control's "dealt to and dealt BY") carries one
-- Parun.Types.PreventAllDamage per direction over the same slot.
--
-- A by-direction shield names no recipient, so it covers a player as much as a
-- permanent.
--
-- Not CR 609.7a's CHOSEN source (Parun.Types.PreventAllDamage's
-- @chosenSource@): a TARGETED source is declared on the stack (CR 601.2c), so
-- there is no property for CR 615.9 to recheck at the damage event.
data DamageDirection
  = DealtTo
  | DealtBy
  deriving (Bounded, Enum, Eq, Ord, Show)
