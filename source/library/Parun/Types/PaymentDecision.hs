{-# LANGUAGE Safe #-}

module Parun.Types.PaymentDecision where

-- | CR 118.12a: a player's answer to a cost a resolving spell or ability offers
-- them (Mana Leak's "unless its controller pays {3}"). Not OptionalDecision,
-- which is asked of the RESOLVING object's controller; this one is asked of
-- whichever player the card names.
--
-- A DECISION rather than a Parun.Types.Payment: CR 118.12's "if [a player]
-- does" checks whether the player chose to pay, regardless of what events
-- actually occurred.
data PaymentDecision
  = Declines
  | Pays
  deriving (Bounded, Enum, Eq, Ord, Show)
