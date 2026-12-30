{-# LANGUAGE Safe #-}

module Parun.Types.LibraryPosition where

-- | CR 401.2: the end of a library a card arrives at, once settled; a choice of
-- end is Parun.Types.LibraryPlacement's.
data LibraryPosition
  = Top
  | Bottom
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The end a move that says nothing about one uses, as CR 103.5's mulligan does.
--
-- (Parun.MulliganSpec, Parun.TargetSpec)
defaultValue :: LibraryPosition
defaultValue = Bottom
