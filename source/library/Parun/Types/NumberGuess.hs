{-# LANGUAGE Safe #-}

module Parun.Types.NumberGuess where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.GuessSubject's SecretNumber arm: the range the
-- secret number was chosen from, and where the number guessed is bound for a
-- later clause ("the number they guessed"). A number chosen before the secret
-- one is not offered:
-- docs/decisions/a-guess-at-a-secret-number-offers-only-the-numbers-it-could-be.md.
data NumberGuess = MkNumberGuess
  { least :: Natural.Natural,
    most :: Natural.Natural,
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
