{-# LANGUAGE Safe #-}

module Parun.Types.FlipStop where

-- | What ends a Parun.Types.FlipCount's UntilLoss flipping besides CR 705.2's lost flip.
data FlipStop
  = -- | Only a lost flip (Mirror March's "until you lose a flip").
    AtLoss
  | -- | A lost flip, or the flipper choosing to stop after a won one (CR 608.2d; Fiery Gambit's "or choose to stop flipping").
    AtLossOrChoice
  deriving (Bounded, Enum, Eq, Ord, Show)
