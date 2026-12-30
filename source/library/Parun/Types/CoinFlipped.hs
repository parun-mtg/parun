{-# LANGUAGE Safe #-}

module Parun.Types.CoinFlipped where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 705.1's flip as a game event: who flipped, and whether CR 705.2 made it
-- a win. Recorded on every flip.
--
-- Nothing is CR 705.2's flip that no player wins or loses, which a Lost
-- TriggerCondition.FlipsCoin must not match as it does Just False
-- (data/scenarios/card-trigger/cr-705-2-a-winnerless-flip-fires-neither-trigger.json).
--
-- Such a flip still reaches Just True when CR 705.3 states a win
-- (data/scenarios/coin/cr-705-3-reaches-the-flip-cr-705-2-leaves-winnerless.json).
--
-- Construct with brace syntax everywhere: positional construction absorbs a new
-- field in argument order with nothing red.
data CoinFlipped = MkCoinFlipped
  { flipper :: PlayerId.PlayerId,
    won :: Maybe Bool
  }
  deriving (Eq, Ord, Show)
