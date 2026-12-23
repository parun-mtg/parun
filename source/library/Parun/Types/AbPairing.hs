{-# LANGUAGE Safe #-}

module Parun.Types.AbPairing where

-- | Two deck list files `parun ab` plays against each other.
data AbPairing = MkAbPairing
  { -- | Seat 1's.
    one :: FilePath,
    -- | Seat 2's.
    two :: FilePath
  }
  deriving (Eq, Ord, Show)
