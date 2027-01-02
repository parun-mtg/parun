{-# LANGUAGE Safe #-}

module Parun.Types.OptionList where

-- | A list the rules give, each of whose members is an option of a
-- Parun.Types.DeckChoice, so that no card writes it out.
data OptionList
  = -- | CR 205.3m: each creature type, which the option adds to the card.
    CreatureTypes
  | -- | CR 207.2c / 702: each keyword ability and ability word (RulesText.everyNamed), whose having
    -- the option writes into the card's blanks.
    NamedAbilities
  deriving (Bounded, Enum, Eq, Ord, Show)
