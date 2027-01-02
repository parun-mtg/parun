{-# LANGUAGE Safe #-}

module Parun.Types.PlayedAs where

-- | CR 601.3 / 305.1: what a Parun.Types.PlayAsCopy permission lets a player play a card as.
data PlayedAs
  = -- | CR 305.1: a land play, as an admitted card chosen at random.
    LandAtRandom
  | -- | CR 601.3: a cast, as an admitted card of the player's choice.
    SpellOfChoice
  | -- | CR 201.4 / 601.3: a cast, as a card of its mana cost the player names, none twice.
    SpellNamed
  | -- | CR 201.4 / 601.1a: SpellNamed, or a land play where the card named is a land.
    CardNamed
  deriving (Bounded, Enum, Eq, Ord, Show)
