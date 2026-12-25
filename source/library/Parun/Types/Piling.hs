{-# LANGUAGE Safe #-}

module Parun.Types.Piling where

-- | CR 700.3: whether the objects a Parun.Types.MoveToZone moves are a pile.
data Piling
  = -- | They are not.
    Unpiled
  | -- | They are, in an order anyone who saw them knows: Abstract
    -- Performance's "in a face-down pile".
    Piled
  | -- | CR 701.24a: they are, and move in the order Prompt.Shuffle answers
    -- (Ghastly Conscription).
    Shuffled
  deriving (Bounded, Enum, Eq, Ord, Show)
