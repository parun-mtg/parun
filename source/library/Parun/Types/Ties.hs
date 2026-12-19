{-# LANGUAGE Safe #-}

module Parun.Types.Ties where

-- | Whether a value tied for the most members' still counts as the most common.
data Ties
  = -- | CR 105.2: tied values count, "the most common color ... or a color tied for most common" (Heroic Defiance).
    TiesIncluded
  | -- | CR 105.2: only an untied value counts, "the most common color ... but isn't tied for most common" (Call to Arms).
    TiesExcluded
  deriving (Bounded, Enum, Eq, Ord, Show)
