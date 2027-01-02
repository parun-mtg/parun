{-# LANGUAGE Safe #-}

module Parun.Types.GameExit where

-- | Why an object left the game rather than moving to a zone.
data GameExit
  = -- | CR 800.4a: its owner left the game.
    OwnerLeft
  | -- | CR 730.4a: an effect brought it into a subgame.
    IntoSubgame
  | -- | CR 400.11: an effect put it outside the game.
    PutOutside
  deriving (Bounded, Enum, Eq, Ord, Show)
