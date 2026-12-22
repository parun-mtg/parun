{-# LANGUAGE Safe #-}

module Parun.Types.Sight where

-- | CR 400.2 / 701.20a: how much of an object the players saw as it moved.
data Sight
  = -- | CR 400.2: some player could not see it.
    Unseen
  | -- | CR 400.2: every player could see it, without its being revealed.
    Seen
  | -- | CR 701.20a: it was revealed.
    Revealed
  deriving (Bounded, Enum, Eq, Ord, Show)
