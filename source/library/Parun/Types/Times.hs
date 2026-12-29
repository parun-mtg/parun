{-# LANGUAGE Safe #-}

module Parun.Types.Times where

-- | One quantity times another (CR 107.1): "3 life for each creature attacking
-- you", its factor a literal, or Angry Mob's "during your turn" count, its
-- factor Quantity.IsActivePlayer.
--
-- PARAMETRIC in the quantity for Parun.Types.Quotient's reason: the inner value
-- is a whole Quantity and Quantity names this record.
data Times quantity = MkTimes
  { factor :: quantity,
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
