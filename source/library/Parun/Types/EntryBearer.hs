{-# LANGUAGE Safe #-}

module Parun.Types.EntryBearer where

-- | CR 113.7: whose triggered ability a Parun.Types.CausingEntry watches.
data EntryBearer
  = -- | Any object's (Strict Proctor).
    AnyObject
  | -- | The entering permanent's own (Aboleth Spawn).
    TheEntrant
  deriving (Bounded, Enum, Eq, Ord, Show)
