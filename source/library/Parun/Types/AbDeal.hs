{-# LANGUAGE Safe #-}

module Parun.Types.AbDeal where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbPairing as AbPairing

-- | One of `parun ab`'s deals, played twice from one seed.
data AbDeal = MkAbDeal
  { pairing :: AbPairing.AbPairing,
    -- | Its index among its pairing's in the batch, which says who plays first
    -- (Parun.Play.Match.firstAt).
    number :: Natural.Natural,
    -- | How it ended with the change in seat 1.
    inOne :: AbEnding.AbEnding,
    -- | How it ended with the change in seat 2.
    inTwo :: AbEnding.AbEnding
  }
  deriving (Eq, Show)
