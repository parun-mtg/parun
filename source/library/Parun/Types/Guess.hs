{-# LANGUAGE Safe #-}

module Parun.Types.Guess where

import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Guess arm: a player guesses at
-- something hidden from them, and whether they were right is bound for a later
-- clause.
data Guess = MkGuess
  { subject :: GuessSubject.GuessSubject,
    -- | Who guesses: ONE seat, Parun.Types.ChosenPermanents' chooser.
    guesser :: PlayerRef.PlayerRef,
    -- | Binds 1 for a right guess and 0 for a wrong one, Effect.FlipCoin's
    -- shape; cleared when no guess was made.
    right :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
