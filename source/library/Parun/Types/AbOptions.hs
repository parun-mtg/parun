{-# LANGUAGE Safe #-}

module Parun.Types.AbOptions where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbPool as AbPool
import qualified Parun.Types.SequentialTest as SequentialTest

-- | What `parun ab` plays, beside what its bots do (MatchOptions).
data AbOptions = MkAbOptions
  { decks :: AbPool.AbPool,
    -- | Deals of each pairing in a batch, the pool's own number when absent.
    batch :: Maybe Natural.Natural,
    -- | The most batches played, the pool's own number when absent.
    maxBatches :: Maybe Natural.Natural,
    test :: SequentialTest.SequentialTest,
    -- | Batches played at once.
    jobs :: Natural.Natural,
    -- | The seconds a game may take before it counts as failed.
    limit :: Natural.Natural,
    -- | The directory holding each experiment's.
    out :: FilePath
  }
  deriving (Eq, Show)

none :: AbOptions
none = MkAbOptions {decks = AbPool.Pauper, batch = Nothing, maxBatches = Nothing, test = SequentialTest.standard, jobs = 1, limit = 7200, out = "_scratch/ab"}
