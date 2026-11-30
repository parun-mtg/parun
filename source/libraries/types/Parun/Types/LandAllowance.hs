{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.LandAllowance where

import qualified Data.Data as Data
import qualified Parun.Types.Quantity as Quantity

-- | CR 305.2: how far a continuous effect raises the number of lands a player
-- may play each turn.
data LandAllowance
  = -- | This many more, read against the source (Exploration, Azusa, Lost but
    -- Seeking; Nahiri's Lithoforming's X, CR 611.2d).
    Additional Quantity.Quantity
  | -- | Any number (Naya): CR 305.2a's comparison never forbids a play.
    AnyNumber
  deriving (Data.Data, Eq, Ord, Show)
