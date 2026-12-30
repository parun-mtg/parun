{-# LANGUAGE Safe #-}

module Parun.Types.TurnUpProcedure where

-- | CR 708.7: which turn-face-up procedure a player is taking, since two may be
-- open at different costs (CR 701.40c).
data TurnUpProcedure
  = -- | CR 702.37e: pay what the permanent's morph cost would be if it were face up.
    Morph
  | -- | CR 702.168d: pay what the permanent's disguise cost would be if it were face up.
    Disguise
  | -- | CR 701.40b: show that a manifested card is a creature card and pay its mana cost.
    Manifest
  | -- | CR 701.58b: show that a cloaked card is a creature card and pay its mana cost.
    Cloak
  deriving (Bounded, Enum, Eq, Ord, Show)
