{-# LANGUAGE Safe #-}

module Parun.Types.TimeTravelChoice where

-- | CR 701.56a: what time travel does to an object. One absent from the answer was not chosen.
data TimeTravelChoice
  = -- | CR 701.56a: put a time counter on the object.
    Add
  | -- | CR 701.56a: remove a time counter from the object.
    Remove
  deriving (Eq, Ord, Show)
