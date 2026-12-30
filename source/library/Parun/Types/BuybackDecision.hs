{-# LANGUAGE Safe #-}

module Parun.Types.BuybackDecision where

-- | CR 702.27a: a player's answer to buyback's offer of an additional cost
-- (CR 601.2b), not a report of a payment that has happened.
data BuybackDecision
  = -- | Pays no buyback cost.
    Declines
  | -- | Pays the buyback cost.
    BuysBack
  | -- | Takes the spell back: the cast rewinds (CR 734.1, 601.2e).
    Withdraws
  deriving (Eq, Ord, Show)
