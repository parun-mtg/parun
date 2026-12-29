{-# LANGUAGE Safe #-}

module Parun.Types.RevealedThisWay where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.RevealTiming as RevealTiming

-- | CR 603.11 / 607.2h: what the bearer's own draw-time reveal must show, and,
-- where it matters, when.
--
-- Rowen states no timing: it fires on CR 121.8's deferred reveal too. Booby
-- Trap states AsDrawn: a card kept face down by CR 121.8 has no name as it is
-- drawn, so its later reveal must not answer. For the same reason Sea of Sand's
-- "draws a nonland card" is AsDrawn's nonland card or any OnceCast one
-- (data/scenarios/planechase/cr-121-8-sea-of-sand-*). OnceCast also reads a
-- kept card paid away unrevealed (GameEvent.KeptDrawUnrevealed); a condition
-- stating no timing reads only a reveal.
data RevealedThisWay = MkRevealedThisWay
  { card :: Filter.Filter Keyword.Keyword,
    timing :: Maybe RevealTiming.RevealTiming
  }
  deriving (Eq, Ord, Show)
