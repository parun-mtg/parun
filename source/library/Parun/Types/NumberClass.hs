{-# LANGUAGE Safe #-}

module Parun.Types.NumberClass where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Parity as Parity

-- | Which whole numbers a reader asks for: Condition.IsNumber of its quantity,
-- DiceReading.Matching of each result of a roll.
data NumberClass
  = -- | A prime number, as Zimone, All-Questioning's reminder text lists them; no rule defines primality.
    Prime
  | -- | An even or an odd number (Chaos Moon's "if the number is odd").
    OfParity Parity.Parity
  | -- | One number and no other (Luck Bobblehead's "if you rolled 6").
    Exactly Natural.Natural
  deriving (Eq, Ord, Show)
