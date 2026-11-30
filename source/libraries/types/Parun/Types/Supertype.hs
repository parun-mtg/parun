{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Supertype where

import qualified Data.Data as Data

-- | CR 205.4a
data Supertype
  = -- | CR 205.4c
    Basic
  | -- | CR 205.4d, CR 205.4e
    Legendary
  | -- | CR 205.4h
    Ongoing
  | -- | CR 205.4g
    Snow
  | -- | CR 205.4f
    World
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
