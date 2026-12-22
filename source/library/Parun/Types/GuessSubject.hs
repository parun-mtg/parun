{-# LANGUAGE Safe #-}

module Parun.Types.GuessSubject where

import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.NumberGuess as NumberGuess

-- | What a Parun.Types.Guess is about.
data GuessSubject
  = -- | CR 400.2: whether a proposition holds of cards hidden from the guesser (Master of Predicaments).
    Cards CardGuess.CardGuess
  | -- | CR 608.2d: which number was secretly chosen for the source, revealed once guessed (The Toymaker's Trap).
    SecretNumber NumberGuess.NumberGuess
  deriving (Eq, Ord, Show)
