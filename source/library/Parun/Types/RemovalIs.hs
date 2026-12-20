{-# LANGUAGE Safe #-}

module Parun.Types.RemovalIs where

-- | Which departures a leaves-the-battlefield trigger admits by the keyword
-- action that made them (Moved.removal).
data RemovalIs
  = -- | Every departure.
    AnyRemoval
  | -- | Only a destruction (CR 701.8a).
    Destroyed
  | -- | Every departure but a sacrifice (CR 701.21a).
    NotSacrificed
  deriving (Bounded, Enum, Eq, Ord, Show)
