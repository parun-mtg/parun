{-# LANGUAGE Safe #-}

module Parun.Types.ChoiceOrdinal where

-- | CR 607.2d: which of an ability's ordered choices of one quality a reader
-- names, or a choice writes ("the first chosen type", "the second chosen
-- type"), or after every earlier one. A card making one choice reads it as
-- the First.
data ChoiceOrdinal
  = -- | CR 607.2d: the first choice, and a card's only one.
    First
  | -- | CR 607.2d: the second choice.
    Second
  | -- | CR 607.2d: the third choice.
    Third
  | -- | CR 607.2e: a new choice after every earlier one, and read back as the newest.
    Latest
  deriving (Bounded, Enum, Eq, Ord, Show)
