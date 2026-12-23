{-# LANGUAGE Safe #-}

module Parun.Types.AbVerdict where

-- | What `parun ab` found of a change.
data AbVerdict
  = Better
  | NotBetter
  | -- | The test ran out of batches first.
    Undecided
  deriving (Eq, Show)
