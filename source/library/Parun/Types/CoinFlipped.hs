{-# LANGUAGE Safe #-}

module Parun.Types.CoinFlipped where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 705.1's flip as a game event: who flipped, and whether CR 705.2 made it
-- a win. Recorded on every flip.
--
-- The outcome is Nothing for CR 705.2's flip that no player wins or loses
-- (Molten Sentry, through Parun.Types.EntryRewrite's ChoiceByCoinFlip), which
-- is not Just False, a flip the flipper called and missed: a Lost
-- TriggerCondition.FlipsCoin matches the second and not the first. Proved by
-- data/scenarios/card-trigger's "CR 705.2 a winnerless flip fires neither
-- trigger".
--
-- Such a flip still reaches Just True when CR 705.3 states a win (Edgar, King
-- of Figaro), proved by data/scenarios/coin's "CR 705.3 reaches the flip CR
-- 705.2 leaves winnerless".
--
-- No face: an effect that reads the face reads it off the tally
-- Parun.Types.FlipCoin binds, never off the log.
--
-- Construct with brace syntax everywhere: positional construction absorbs a new
-- field in argument order with nothing red (#2009, #2021).
data CoinFlipped = MkCoinFlipped
  { flipper :: PlayerId.PlayerId,
    won :: Maybe Bool
  }
  deriving (Eq, Ord, Show)
