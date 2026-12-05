{-# LANGUAGE Safe #-}

module Parun.Types.CausedAct where

-- | Which act Parun.Types.ForbiddenAct's CausedTo says a spell or ability
-- can't cause a player to perform.
data CausedAct
  = -- | CR 701.9: discarding a card.
    Discard
  | -- | CR 701.21: sacrificing a permanent.
    Sacrifice
  deriving (Bounded, Enum, Eq, Ord, Show)
