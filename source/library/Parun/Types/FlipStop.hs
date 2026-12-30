{-# LANGUAGE Safe #-}

module Parun.Types.FlipStop where

import qualified Parun.Types.Quantity as Quantity

-- | What ends a Parun.Types.FlipCount's UntilLoss flipping besides CR 705.2's lost flip.
data FlipStop
  = -- | Only a lost flip.
    AtLoss
  | -- | A lost flip, or the flipper choosing to stop after a won one (CR 608.2d).
    AtLossOrChoice
  | -- | A lost flip, or that many flips made, read once before the first.
    AtLossOrCount Quantity.Quantity
  deriving (Eq, Ord, Show)
