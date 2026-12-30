{-# LANGUAGE Safe #-}

module Parun.Types.CardSelection where

-- | How a card is picked where the rules leave it open: at random or by a
-- player's choice. CR 701.9b's "at random" is not a choice, so the two raise
-- different prompts. A CR 608.2d branch is picked the same two ways.
data CardSelection
  = -- | Nobody decides.
    AtRandom
  | -- | A player decides.
    ByChoice
  deriving (Bounded, Enum, Eq, Ord, Show)
