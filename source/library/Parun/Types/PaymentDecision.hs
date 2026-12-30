{-# LANGUAGE Safe #-}

module Parun.Types.PaymentDecision where

-- | CR 118.12a: a player's answer to a cost a resolving spell or ability offers
-- them. OptionalDecision is asked of the RESOLVING object's controller; this
-- one of whichever player the card names.
--
-- A decision rather than a Parun.Types.Payment: CR 118.12's "if [a player]
-- does" checks the choice to pay, regardless of what events occurred.
data PaymentDecision
  = Declines
  | Pays
  deriving (Bounded, Enum, Eq, Ord, Show)
