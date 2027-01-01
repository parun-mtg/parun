{-# LANGUAGE Safe #-}

module Parun.Types.SourceQuality where

-- | What a mana symbol asks of the source of the one mana paying it, whatever
-- that mana's type (Parun.Types.ManaSymbol.FromSource).
data SourceQuality
  = -- | CR 107.4h: {S}, a snow source.
    Snow
  | -- | {L}, a legendary source (Keeper of the Crown's ruling, 2024-11-08).
    Legendary
  | -- | {Z}, a source that could add two or more colors (Experiment Five's reminder text).
    Rainbow
  deriving (Bounded, Enum, Eq, Ord, Show)
