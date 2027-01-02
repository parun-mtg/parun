{-# LANGUAGE Safe #-}

module Parun.Types.CopyPart where

-- | How much of a card Parun.Types.CopyOriginal's random pick is copied.
data CopyPart
  = -- | The card.
    Whole
  | -- | CR 709.5b: one of its halves alone, chosen by the effect's controller.
    OneHalf
  deriving (Bounded, Enum, Eq, Ord, Show)
