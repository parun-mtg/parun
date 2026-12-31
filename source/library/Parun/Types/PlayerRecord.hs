{-# LANGUAGE Safe #-}

module Parun.Types.PlayerRecord where

-- | Which game-long tally on Parun.Types.Player that Parun.Types.Quantity's
-- Recorded reads.
data PlayerRecord
  = -- | CR 309.7: dungeons completed (Player.completedDungeons).
    DungeonsCompleted
  | -- | CR 903.8: commander casts from the command zone, every commander's summed.
    CommanderCasts
  | -- | CR 903.8: the highest commander tax among that player's commanders, in mana.
    CommanderTax
  | -- | CR 701.54c: times the Ring has tempted that player (Player.ringTemptations).
    RingTemptations
  deriving (Bounded, Enum, Eq, Ord, Show)
