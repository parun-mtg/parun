{-# LANGUAGE Safe #-}

module Parun.Types.RevealedThisWay where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.RevealTiming as RevealTiming

-- | CR 603.11 / 607.2h: what the bearer's own draw-time reveal must show, and,
-- where it matters, when.
--
-- A card kept face down by CR 121.8 has no characteristics as it is drawn, so a
-- condition on the card as drawn must state AsDrawn. OnceCast also reads a kept
-- card paid away unrevealed (GameEvent.KeptDrawUnrevealed); a condition stating
-- no timing reads only a reveal
-- (data/scenarios/planechase/cr-121-8-sea-of-sand-*).
data RevealedThisWay = MkRevealedThisWay
  { card :: Filter.Filter Keyword.Keyword,
    timing :: Maybe RevealTiming.RevealTiming
  }
  deriving (Eq, Ord, Show)
