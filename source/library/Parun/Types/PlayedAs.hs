{-# LANGUAGE Safe #-}

module Parun.Types.PlayedAs where

-- | CR 601.3 / 305.1: what a Parun.Types.PlayAsCopy permission lets a player play a card as.
data PlayedAs
  = -- | CR 305.1: a land play, as an admitted card chosen at random.
    LandAtRandom
  | -- | CR 601.3: a cast, as an admitted card of the player's choice.
    SpellOfChoice
  deriving (Bounded, Enum, Eq, Ord, Show)
