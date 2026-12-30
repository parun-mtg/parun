{-# LANGUAGE Safe #-}

module Parun.Types.NameReading where

-- | Which names of a card in the Oracle card reference a name question counts
-- (Parun.Types.Prompt's ReferenceNames).
data NameReading
  = -- | CR 612.7: its names where it is, off the stack, plus a double-faced card's back face.
    OffStack
  | -- | Every name a player may choose, each judged by its own face (CR 201.4).
    Choosable
  deriving (Bounded, Enum, Eq, Ord, Show)
