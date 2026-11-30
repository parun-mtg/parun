{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ChoiceOfCounters where

import qualified Data.Data as Data
import qualified Numeric.Natural as Natural
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1c / Boot Nipper, Grimdancer: "enters with your choice of [count
-- different] counters from among" the pool's kinds, each chosen kind placed at
-- its pool amount.
--
-- The codec rejects a count of zero or of the whole pool, which offer no
-- choice: the whole pool is a plain WithCounters.
data ChoiceOfCounters = MkChoiceOfCounters
  { from :: WithCounters.WithCounters,
    count :: Natural.Natural
  }
  deriving (Data.Data, Eq, Ord, Show)
