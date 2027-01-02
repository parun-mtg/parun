{-# LANGUAGE Safe #-}

module Parun.Types.GameExit where

-- | Why an object is gone without having moved to another zone.
data GameExit
  = -- | CR 800.4a: its owner left the game.
    OwnerLeft
  | -- | CR 730.4a: an effect brought it into a subgame.
    IntoSubgame
  | -- | CR 400.11: an effect put it outside the game.
    PutOutside
  | -- | CR 731.2b: it became part of a permanent, which did not enter; a merging spell's is not recorded.
    IntoPermanent
  deriving (Bounded, Enum, Eq, Ord, Show)
