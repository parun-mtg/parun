{-# LANGUAGE Safe #-}

module Parun.Types.LibraryDeparture where

-- | How a card left a library, as Parun.Types.Filter.LeftLibraryThisTurn asks
-- it. Not an explore (CR 701.44a), nor a tutor.
data LibraryDeparture
  = -- | Drawn (CR 121.1).
    Drawn
  | -- | The latest card a player drew this turn (CR 121.1), until that player's next draw.
    LastDrawn
  | -- | Milled (CR 701.17a).
    Milled
  | -- | Put into the graveyard by a surveil (CR 701.25a).
    Surveilled
  deriving (Bounded, Enum, Eq, Ord, Show)
