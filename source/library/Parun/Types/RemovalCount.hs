{-# LANGUAGE Safe #-}

module Parun.Types.RemovalCount where

import qualified Parun.Types.Quantity as Quantity

-- | How many counters Parun.Types.RemoveCountersAmong takes off, the player
-- dividing them where there is a choice (CR 608.2d).
data RemovalCount
  = -- | That many, and not an option where fewer are there (CR 608.2d).
    Exactly Quantity.Quantity
  | -- | Any number from none to that many.
    UpTo Quantity.Quantity
  | -- | Any number, none included.
    AnyNumber
  | -- | Every one there, with nothing to divide.
    All
  deriving (Eq, Ord, Show)

-- | The count the card writes, for a caller reading every Quantity an effect
-- holds.
quantityOf :: RemovalCount -> Maybe Quantity.Quantity
quantityOf x = case x of
  Exactly quantity -> Just quantity
  UpTo quantity -> Just quantity
  AnyNumber -> Nothing
  All -> Nothing
