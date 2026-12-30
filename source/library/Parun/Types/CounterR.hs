{-# LANGUAGE Safe #-}

module Parun.Types.CounterR where

import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.Scaling as Scaling

-- | The payload of Parun.Types.ReplacementEffect's CounterR arm: which
-- counter placements are intercepted, and how the number placed is scaled.
data CounterR = MkCounterR
  { matching :: CounterPattern.CounterPattern,
    scaling :: Scaling.Scaling,
    -- | CR 614.1a / 101.2: applying it also bars that player from more of the kind until cleanup.
    --
    -- Unprinted: a bar on a permanent receiving counters; Parun.CardSpec's
    -- "barsAdditional only on a player pattern" keeps it out of card data.
    barsAdditional :: Bool
  }
  deriving (Eq, Ord, Show)
