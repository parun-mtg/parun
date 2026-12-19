{-# LANGUAGE Safe #-}

module Parun.Types.NumberClass where

import qualified Parun.Types.Parity as Parity

-- | Which kind of whole number Condition.IsNumber asks its quantity to be.
data NumberClass
  = -- | A prime number, as Zimone, All-Questioning's reminder text lists them; no rule defines primality.
    Prime
  | -- | An even or an odd number (Chaos Moon's "if the number is odd").
    OfParity Parity.Parity
  deriving (Eq, Ord, Show)
