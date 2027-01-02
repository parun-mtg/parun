{-# LANGUAGE Safe #-}

module Parun.Types.CompanionUse where

-- | CR 702.139a: what the player who chose a companion may do with it, once a game.
data CompanionUse
  = -- | CR 116.2g: pay {3} to put it into their hand.
    PutIntoHand
  | -- | CR 702.139a before it took {3}: cast it from outside the game ("Old Companion").
    Cast
  deriving (Bounded, Enum, Eq, Ord, Show)
