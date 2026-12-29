{-# LANGUAGE Safe #-}

module Parun.Types.EntwineDecision where

-- | CR 702.42a: a player's answer to entwine's offer of all modes for an
-- additional cost, answered while the spell is being CAST (CR 601.2b). One
-- decision, not two: a player who entwines has announced both the modes and
-- the payment.
data EntwineDecision
  = -- | Pays no entwine cost, choosing modes as printed.
    Declines
  | -- | Pays the entwine cost, choosing all modes.
    Entwines
  | -- | Takes the spell back: the cast rewinds (CR 734.1, 601.2e).
    Withdraws
  deriving (Eq, Ord, Show)
