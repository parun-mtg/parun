{-# LANGUAGE Safe #-}

module Parun.Types.TimeTravelChoice where

-- | CR 701.56a's per-object half of time travel: "put a time counter on it or
-- remove a time counter from it". Absence from the answer is the third
-- option: the object was not chosen.
data TimeTravelChoice
  = -- | CR 701.56a: put a time counter on the object.
    Add
  | -- | CR 701.56a: remove a time counter from the object.
    Remove
  deriving (Eq, Ord, Show)
