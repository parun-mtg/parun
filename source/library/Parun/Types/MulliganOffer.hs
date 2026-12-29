{-# LANGUAGE Safe #-}

module Parun.Types.MulliganOffer where

import qualified Numeric.Natural as Natural

-- | CR 103.5: what a player is told when they declare whether they will take a
-- mulligan: how many they have taken, and what another would cost them. The two
-- differ in a multiplayer game, whose first mulligan is free (CR 103.5c).
--
-- Parun.Engine.Mulligan.offerFor builds both, and takeMulligan bottoms by it,
-- so the prompt and the cost cannot drift apart.
data MulliganOffer = MkMulliganOffer
  { -- | CR 103.5c subtracts FROM this: the raw number of mulligans taken so far,
    -- 0 on the first declaration.
    taken :: Natural.Natural,
    -- | CR 103.5 / 103.5c: how many cards this player would put on the bottom of
    -- their library if they mulligan now. Uncapped by hand size -- the redraw
    -- has not happened yet, and Parun.Engine.Mulligan.takeMulligan's own min against
    -- the redrawn hand is a totality guard, not a rule.
    bottomCount :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
