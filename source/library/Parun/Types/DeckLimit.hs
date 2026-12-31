{-# LANGUAGE Safe #-}

module Parun.Types.DeckLimit where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.EventTeam as EventTeam

-- | How many cards of a card's own name a deck may hold, as the card itself
-- prints it, overriding CR 100.2a's four.
data DeckLimit
  = -- | "A deck can have up to N cards named ~." (CR 100.2a)
    UpTo Natural.Natural
  | -- | "A deck can have any number of cards named ~." (CR 100.2a)
    AnyNumber
  | -- | "This card can't be in your starting deck" (Can't Quite Recall); a sideboard may hold it.
    NotInStartingDeck
  | -- | "You can't include this card in your deck if you're on" this event team (Chandra's Dragonmech).
    NotOnEventTeam EventTeam.EventTeam
  deriving (Eq, Ord, Show)
