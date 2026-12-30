{-# LANGUAGE Safe #-}

module Parun.Types.ComputedLife where

import qualified Parun.Types.LifePerCounter as LifePerCounter
import qualified Parun.Types.Rounding as Rounding

-- | A life payment whose amount the game state fixes as the cost is paid
-- (CR 601.2f), or leaves undefined, which makes the cost unpayable.
data ComputedLife keyword
  = -- | CR 119.4 / 107.1a: half the paying player's life, rounded as printed.
    HalfLife Rounding.Rounding
  | -- | CR 903.4f / 702.124c: colours in the payer's commanders' identity, undefined without one.
    CommanderColorCount
  | -- | CR 119.4 / 402.1: the number of cards in the paying player's hand.
    CardsInHand
  | -- | CR 119.4 / 122.1: this much life per counter of one kind on the permanent the cost is on.
    PerCounterOnThis (LifePerCounter.LifePerCounter keyword)
  deriving (Eq, Ord, Show)
