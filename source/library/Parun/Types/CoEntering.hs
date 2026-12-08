{-# LANGUAGE Safe #-}

module Parun.Types.CoEntering where

-- | CR 614.12: whether an as-enters reveal from hand may show a card entering
-- the battlefield at the same time as the revealing permanent.
data CoEntering
  = -- | Arsenal Thresher's and Port Town's rulings: the hand as it stood before the move.
    Revealable
  | -- | CR 702.38a: amplify's "any other cards that are entering the battlefield at the same time".
    Unrevealable
  deriving (Bounded, Enum, Eq, Ord, Show)
