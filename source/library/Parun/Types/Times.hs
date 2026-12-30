{-# LANGUAGE Safe #-}

module Parun.Types.Times where

-- | CR 107.1: one quantity times another. The factor is Quantity.IsActivePlayer
-- for a "during your turn" count.
data Times quantity = MkTimes
  { factor :: quantity,
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
