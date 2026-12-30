{-# LANGUAGE Safe #-}

module Parun.Types.SideDeck where

-- | CR 103.3a: a supplementary deck a player brings beside their library,
-- shuffled before the game and beginning it in the command zone, face down,
-- head on top.
data SideDeck
  = -- | CR 718.2: the Attraction deck.
    Attraction
  | -- | The Contraption deck, by the Unstable FAQ, CR 701.45a leaving Unstable's mechanics out.
    Contraption
  | -- | CR 901.3: the planar deck.
    Planar
  | -- | CR 904.3: the scheme deck.
    Scheme
  deriving (Bounded, Enum, Eq, Ord, Show)
