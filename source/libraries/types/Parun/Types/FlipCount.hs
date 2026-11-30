{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.FlipCount where

import qualified Data.Data as Data
import qualified Parun.Types.Quantity as Quantity

-- | How many coins one Parun.Types.FlipCoin instruction flips (CR 705.1): a
-- number fixed before the first coin, or as many as it takes to lose one.
data FlipCount
  = -- | That many coins, read once before the first (Ral Zarek's "flip five coins").
    Coins Quantity.Quantity
  | -- | CR 705.2's win\/lose flip, repeated until the flipper loses one (Mirror March's "flip a coin until you lose a flip").
    UntilLoss
  deriving (Data.Data, Eq, Ord, Show)
