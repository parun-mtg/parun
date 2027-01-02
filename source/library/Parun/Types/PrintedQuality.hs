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
  deriving (Bounded, Enum, Eq, Ord, Show)
