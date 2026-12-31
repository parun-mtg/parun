{-# LANGUAGE Safe #-}

module Parun.Types.Supertype where

-- | CR 205.4a
data Supertype
  = -- | CR 205.4c
    Basic
  | -- | Printed on Unstable's cards and in no CR 205.4a list (Parun.SubtypeSpec).
    Host
  | -- | CR 205.4d, CR 205.4e
    Legendary
  | -- | CR 205.4h
    Ongoing
  | -- | CR 205.4g
    Snow
  | -- | CR 205.4f
    World
  deriving (Bounded, Enum, Eq, Ord, Show)
