{-# LANGUAGE Safe #-}

module Parun.Types.LoyaltyMeasure where

import qualified Parun.Types.CountedLoyalty as CountedLoyalty

-- | What a permanent's loyalty is in place of the loyalty counters put on it
-- (CR 306.5c).
data LoyaltyMeasure
  = -- | Its toughness (docs/decisions/what-a-toughness-that-is-loyalty-does.md).
    Toughness
  | -- | A count of permanents (docs/decisions/what-a-loyalty-that-counts-permanents-does.md).
    Permanents CountedLoyalty.CountedLoyalty
  deriving (Eq, Ord, Show)
