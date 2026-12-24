{-# LANGUAGE Safe #-}

module Parun.Types.EndedGame where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.LoggedEvent as LoggedEvent

-- | CR 104.1: the end of a game of the match another game goes on from: one it
-- restarted (CR 728.1), or a subgame of it (CR 730.1a).
data EndedGame = MkEndedGame
  { -- | Which game of the match it was (MatchScope.gameNumber).
    game :: Natural.Natural,
    -- | The number of its final turn.
    turn :: Natural.Natural,
    -- | That turn's log (Turn.eventsThisTurn), oldest first, its CR 708.9 /
    -- 702.106e end-of-game reveals included; in a seat's view, what it witnessed.
    events :: Seq.Seq LoggedEvent.LoggedEvent
  }
  deriving (Eq, Ord, Show)
