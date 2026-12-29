{-# LANGUAGE Safe #-}

module Parun.Types.OutsideDestination where

-- | CR 400.11b: where an instruction that brings a card into the game from
-- outside it puts that card. Not a 'Parun.Types.Zone.Zone', which cannot name
-- an end of a library (CR 401.2).
data OutsideDestination
  = -- | Death Wish\'s "put a card you own from outside the game into your hand",
    -- and the rest of the wish cycle\'s (CR 400.11b).
    Hand
  | -- | The Raven\'s Warning\'s "put a card you own from outside the game on top
    -- of your library" (CR 401.2).
    --
    -- The END is in the constructor rather than a
    -- 'Parun.Types.LibraryPosition.LibraryPosition' field, this type\'s "one arm
    -- per sentence" -- Scryfall @o:"outside the game"@, 2026-09-16, no printing
    -- names the bottom.
    LibraryTop
  | -- | Research\'s "shuffle ... into your library", even with nothing brought (CR 701.24a, 701.24d).
    LibraryShuffled
  | -- | Opposition Agent\'s "they exile each card they find", over a search that
    -- also reaches outside the game (CR 701.23j).
    Exile
  deriving (Bounded, Enum, Eq, Ord, Show)
