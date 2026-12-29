{-# LANGUAGE Safe #-}

module Parun.Types.LibraryPosition where

-- | CR 401.2: a library is an ORDERED pile, so a card put into one arrives at
-- a position (Griptide's "on top of its owner's library").
--
-- STAYS two-valued: "the object's owner chooses which end" (Aetherspouts) is
-- Parun.Types.LibraryPlacement's job, so that every consumer of this type gets
-- an end that is already settled.
data LibraryPosition
  = Top
  | Bottom
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The position a move that says nothing about one uses.
--
-- BOTTOM, and two arrivals OBSERVE it: CR 103.5's mulligan puts the returned
-- cards on the bottom through this same funnel, which Parun.MulliganSpec pins,
-- and Parun.TargetSpec's Riftsweeper control reads a bottomed arrival as the
-- unshuffled comparand for CR 701.24a. A card that means the top says so.
defaultValue :: LibraryPosition
defaultValue = Bottom
