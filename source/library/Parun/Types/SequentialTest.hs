{-# LANGUAGE Safe #-}

module Parun.Types.SequentialTest where

-- | A sequential probability ratio test of whether a change wins half of the
-- deals that count, or more (Parun.Play.Ab.Score).
data SequentialTest = MkSequentialTest
  { -- | The share it wins if it is better, above a half.
    share :: Double,
    -- | The chance of calling a change that wins half better.
    alpha :: Double,
    -- | The chance of calling a change that wins `share` not better.
    beta :: Double
  }
  deriving (Eq, Show)

standard :: SequentialTest
standard = MkSequentialTest {share = 0.7, alpha = 0.05, beta = 0.05}
