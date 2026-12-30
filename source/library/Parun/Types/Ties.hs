{-# LANGUAGE Safe #-}

module Parun.Types.Ties where

-- | Whether a value tied for the most members' still counts as the most common.
data Ties
  = -- | CR 105.2: tied values count, "or a color tied for most common".
    TiesIncluded
  | -- | CR 105.2: only an untied value counts, "but isn't tied for most common".
    TiesExcluded
  deriving (Bounded, Enum, Eq, Ord, Show)
