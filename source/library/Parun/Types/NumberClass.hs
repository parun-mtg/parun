{-# LANGUAGE Safe #-}

module Parun.Types.NumberClass where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Parity as Parity

-- | Which whole numbers a reader asks for.
data NumberClass
  = -- | A prime number, which no rule defines (Zimone, All-Questioning's reminder text).
    Prime
  | -- | An even or an odd number (Chaos Moon).
    OfParity Parity.Parity
  | -- | One number and no other (Luck Bobblehead).
    Exactly Natural.Natural
  | -- | A square number (Zimone's Homework).
    Square
  | -- | A Fibonacci number: 0, 1, 1, 2, 3, 5, each the sum of the two before (Zimone's Homework).
    Fibonacci
  | -- | A lazy caterer number: 1, 2, 4, 7, 11, one above a triangular one (Zimone's Homework).
    LazyCaterer
  deriving (Eq, Ord, Show)
