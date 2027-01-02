{-# LANGUAGE Safe #-}

module Parun.Types.Arithmetic where

import qualified Data.Traversable as Traversable
import qualified Parun.Types.Exponentiation as Exponentiation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.SquareRoot as SquareRoot
import qualified Parun.Types.Times as Times

-- | CR 107.1's calculations over a number, parametric in it because Quantity
-- names this type. Every structural walk over Parun.Types.Quantity descends
-- through 'traverse' below, so a new calculation is compile-forced there once.
data Arithmetic quantity
  = -- | CR 208.2: composition, so a printed 1+* needs no constructor of its own.
    Plus (Plus.Plus quantity)
  | -- | CR 107.1a: one quantity divided by another, rounded the way the card prints.
    Quotient (Quotient.Quotient quantity)
  | -- | CR 107.1: one quantity times another.
    Times (Times.Times quantity)
  | -- | CR 107.1: a base raised to an exponent.
    Exponentiation (Exponentiation.Exponentiation quantity)
  | -- | CR 107.1a: a square root, rounded the way the card prints.
    SquareRoot (SquareRoot.SquareRoot quantity)
  | -- | CR 107.1b: the inner quantity negated, maybe negative; a count reader saturates at 0.
    Negate quantity
  | -- | CR 107.1b: the inner quantity, or zero in place of a negative one.
    NonNegative quantity
  deriving (Eq, Ord, Show)

instance Functor Arithmetic where
  fmap = Traversable.fmapDefault

instance Foldable Arithmetic where
  foldMap = Traversable.foldMapDefault

instance Traversable Arithmetic where
  traverse f arithmetic = case arithmetic of
    Plus (Plus.MkPlus left right) -> fmap Plus (Plus.MkPlus <$> f left <*> f right)
    Quotient (Quotient.MkQuotient rounding inner divisor) -> fmap Quotient (Quotient.MkQuotient rounding <$> f inner <*> f divisor)
    Times (Times.MkTimes factor inner) -> fmap Times (Times.MkTimes <$> f factor <*> f inner)
    Exponentiation (Exponentiation.MkExponentiation base power) -> fmap Exponentiation (Exponentiation.MkExponentiation <$> f base <*> f power)
    SquareRoot (SquareRoot.MkSquareRoot rounding inner) -> fmap SquareRoot (SquareRoot.MkSquareRoot rounding <$> f inner)
    Negate inner -> fmap Negate (f inner)
    NonNegative inner -> fmap NonNegative (f inner)
