{-# LANGUAGE Safe #-}

module Parun.Types.NumberGuess where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.SlotName as SlotName

-- | The range a secret number was chosen from, and the slot for the number
-- guessed. A number chosen before the secret one is not offered
-- (docs/decisions/a-guess-at-a-secret-number-offers-only-the-numbers-it-could-be.md).
data NumberGuess = MkNumberGuess
  { least :: Natural.Natural,
    most :: Natural.Natural,
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
