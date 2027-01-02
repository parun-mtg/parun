{-# LANGUAGE Safe #-}

module Parun.Types.PlayerRecord where

-- | Which of a player's own facts that outlast a turn Parun.Types.Quantity's
-- Recorded reads.
data PlayerRecord
  = -- | CR 309.7: dungeons completed (Player.completedDungeons).
    DungeonsCompleted
  | -- | CR 903.3: the cards and tokens in the game that are that player's commanders.
    Commanders
  | -- | CR 903.8: commander casts from the command zone, every commander's summed.
    CommanderCasts
  | -- | CR 903.8: the highest commander tax among that player's commanders, in mana.
    CommanderTax
  | -- | That player's commanders still face down and secret (Command From the Shadows).
    SecretCommanders
  | -- | CR 701.54c: times the Ring has tempted that player (Player.ringTemptations).
    RingTemptations
  | -- | Companions an effect has added for that player this game (Companion.made).
    CompanionsAdded
  | -- | That player's percentage of coolness (Player.coolness).
    Coolness
  | -- | CR 100.6a: games of this match that player has lost (MatchScope.losses).
    GamesLost
  deriving (Bounded, Enum, Eq, Ord, Show)
