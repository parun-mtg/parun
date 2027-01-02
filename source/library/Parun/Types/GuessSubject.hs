{-# LANGUAGE Safe #-}

module Parun.Types.GuessSubject where

import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CharacteristicGuess as CharacteristicGuess
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | What a Parun.Types.Guess is about.
data GuessSubject
  = -- | CR 400.2: whether a proposition holds of cards hidden from the guesser.
    Cards CardGuess.CardGuess
  | -- | CR 608.2d: which number was secretly chosen for the source, revealed once guessed.
    SecretNumber NumberGuess.NumberGuess
  | -- | CR 608.2d: which of the matching permanents the first slot secretly holds; the second binds the guess.
    Permanent (Filter.Filter Keyword.Keyword) SlotName.SlotName SlotName.SlotName
  | -- | CR 201.4: the name of each card, one guess for them all, right in any order.
    Names ObjectRef.ObjectRef
  | -- | CR 608.2d: the artist of a card, revealed with its credit covered; any one of several is right.
    Artist ObjectRef.ObjectRef
  | -- | CR 608.2d: a number of a card named to the guesser, as any whole number.
    Characteristic CharacteristicGuess.CharacteristicGuess
  deriving (Eq, Ord, Show)
