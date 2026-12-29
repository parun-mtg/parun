{-# LANGUAGE Safe #-}

module Parun.Types.ExcessDestination where

-- | CR 120.4a: where the excess damage an effect would deal to a permanent goes
-- instead. Rides the instruction that deals the damage
-- (Parun.Types.DealDamage), because the effect states it: combat damage can
-- never carry it (CR 510.1).
--
-- Not a Parun.Types.ObjectRef: the destination is derived from the damage event
-- being rewritten rather than named by the card.
data ExcessDestination
  = -- | "Excess damage is dealt to that creature's controller instead", read
    -- off the damaged permanent. The only destination printed (Scryfall
    -- @oracle:"excess damage"@, 2026-08-18).
    ToRecipientController
  deriving (Bounded, Enum, Eq, Ord, Show)
