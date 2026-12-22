{-# LANGUAGE Safe #-}

module Parun.Types.EarlierChoices where

-- | CR 607.2d: what a choice does to those its source already carries, which
-- the words reading them back decide ("the chosen name", "a name chosen").
data EarlierChoices
  = -- | The new choice replaces them (Petra Sphinx).
    Forgotten
  | -- | The new choice joins them (Day of the Moon).
    Kept
  deriving (Bounded, Enum, Eq, Ord, Show)
