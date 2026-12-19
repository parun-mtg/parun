{-# LANGUAGE Safe #-}

module Parun.Types.ComputedLife where

import qualified Parun.Types.LifePerCounter as LifePerCounter
import qualified Parun.Types.Rounding as Rounding

-- | The payload of Parun.Types.CostComponent's PayComputedLife arm: a life
-- payment whose amount the game state fixes as the cost is paid (CR 601.2f),
-- or leaves undefined, which makes the cost unpayable.
--
-- PARAMETRIC in the keyword for the CounterKind PerCounterOnThis carries,
-- exactly as Parun.Types.CostComponent is.
data ComputedLife keyword
  = -- | CR 119.4 / 107.1a: half the paying player's life, rounded as printed
    -- (Lurking Evil).
    HalfLife Rounding.Rounding
  | -- | CR 903.4 / 702.124c: the number of colours in the paying player's
    -- commanders' colour identity, undefined without one (CR 903.4f; War Room).
    CommanderColorCount
  | -- | CR 119.4 / 402.1: the number of cards in the paying player's hand (Hand
    -- of Vecna).
    CardsInHand
  | -- | CR 119.4 / 122.1: this much life for each counter of one kind on the
    -- permanent the cost is on (Tornado).
    PerCounterOnThis (LifePerCounter.LifePerCounter keyword)
  deriving (Eq, Ord, Show)
