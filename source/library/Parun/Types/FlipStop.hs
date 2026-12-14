{-# LANGUAGE Safe #-}

module Parun.Types.FlipStop where

import qualified Parun.Types.Quantity as Quantity

-- | What ends a Parun.Types.FlipCount's UntilLoss flipping besides CR 705.2's lost flip.
data FlipStop
  = -- | Only a lost flip (Mirror March's "until you lose a flip").
    AtLoss
  | -- | A lost flip, or the flipper choosing to stop after a won one (CR 608.2d; Fiery Gambit's "or choose to stop flipping").
    AtLossOrChoice
  | -- | A lost flip, or that many flips made, read once before the first (Squee's Revenge's "that many times or until you lose a flip").
    AtLossOrCount Quantity.Quantity
  deriving (Eq, Ord, Show)
