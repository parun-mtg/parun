{-# LANGUAGE Safe #-}

module Parun.Types.ColorWording where

-- | CR 612.2: how a card states a color of mana its data names.
data ColorWording
  = -- | As a color word, "three white mana" (Ardenvale Paladin), which a text change reaches.
    Written
  | -- | As a mana symbol, "{W}{W}" (Catharsis), or not at all, "the same color" (Henge Walker).
    Unwritten
  deriving (Bounded, Enum, Eq, Ord, Show)
