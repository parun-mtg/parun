{-# LANGUAGE Safe #-}

module Parun.Types.PrintedQuality where

-- | A quality of a printing a player may choose one of, no characteristic
-- (CR 109.3).
data PrintedQuality
  = -- | A watermark (PrintingEntry.watermark).
    Watermark
  | -- | CR 206.1: a set, chosen by name and kept by its code (PrintingIdentity.set).
    Set
  | -- | An artist (PrintingFacts.artists).
    Artist
  | -- | A border, as PrintingBorder.word names it.
    Border
  | -- | CR 206.2: a rarity, as Rarity.word names it.
    Rarity
  deriving (Bounded, Enum, Eq, Ord, Show)
