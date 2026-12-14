{-# LANGUAGE Safe #-}

module Parun.Types.FlipCount where

import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.Quantity as Quantity

-- | How many coins one Parun.Types.FlipCoin instruction flips (CR 705.1): a
-- number fixed before the first coin, or as many as it takes to lose one,
-- reach a cap or choose to stop.
data FlipCount
  = -- | That many coins, read once before the first (Ral Zarek's "flip five coins").
    Coins Quantity.Quantity
  | -- | CR 705.2's win\/lose flip, repeated until the flipper loses one or the FlipStop otherwise ends it (Mirror March's "flip a coin until you lose a flip").
    UntilLoss FlipStop.FlipStop
  deriving (Eq, Ord, Show)
