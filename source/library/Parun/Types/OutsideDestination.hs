{-# LANGUAGE Safe #-}

module Parun.Types.OutsideDestination where

-- | CR 400.11b: where a card brought into the game from outside it is put.
data OutsideDestination
  = -- | The player's hand (CR 400.11b).
    Hand
  | -- | The top of the player's library (CR 401.2).
    LibraryTop
  | -- | Shuffled into the player's library, even with nothing brought (CR 701.24a, 701.24d).
    LibraryShuffled
  | -- | Exiled, for a search that also reaches outside the game (CR 701.23j).
    Exile
  deriving (Bounded, Enum, Eq, Ord, Show)
