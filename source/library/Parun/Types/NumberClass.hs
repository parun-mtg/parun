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
  deriving (Eq, Ord, Show)
