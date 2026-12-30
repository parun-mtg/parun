{-# LANGUAGE Safe #-}

module Parun.Types.FlipCount where

import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.Quantity as Quantity

-- | How many coins one Parun.Types.FlipCoin instruction flips (CR 705.1).
data FlipCount
  = -- | That many coins, read once before the first.
    Coins Quantity.Quantity
  | -- | CR 705.2's win\/lose flip, repeated until the flipper loses one or the FlipStop ends it.
    UntilLoss FlipStop.FlipStop
  deriving (Eq, Ord, Show)
