{-# LANGUAGE Safe #-}

module Parun.Types.CoinFace where

-- | CR 705.1: which side of a flipped coin landed face up, the names being the
-- rule's DESIGNATION where the coin has no obvious heads or tails.
--
-- One type for BOTH halves of CR 705.2, which compares them for equality: the
-- face the coin came up (Prompt.FlipCoin) and the face the flipping player
-- called (Prompt.CallCoin).
data CoinFace
  = Heads
  | Tails
  deriving (Bounded, Enum, Eq, Ord, Show)
