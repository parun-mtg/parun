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
    barsAdditional :: Bool,
    -- | CR 705.2: a coin flipped in place of each scaled counter; a loss repeats the Saga's chapter.
    --
    -- Flip ahead's row alone, minted by Parun.Engine.Keyword; Parun.CardSpec's
    -- "no card writes perCoin" keeps it out of card data.
    perCoin :: Bool
  }
  deriving (Eq, Ord, Show)
