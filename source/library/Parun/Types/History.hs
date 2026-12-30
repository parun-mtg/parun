{-# LANGUAGE Safe #-}

module Parun.Types.History where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 608.2i: what this game has done that a reader asks after the turn's log
-- (TurnRegisters.events) that recorded it is cleared, held whole as
-- GameState.history. Belongs to this game alone, so Parun.Engine.Setup's
-- restartGame (CR 728.1) and subgameStateFrom (CR 730.2) begin it again.
data History = MkHistory
  { -- | CR 608.2i: every finished turn of this game, oldest first, appended at the turn handoff.
    pastTurns :: !(Seq.Seq PastTurn.PastTurn),
    -- | CR 800.4i: the departed players whose next turn would have begun, ending their "last turn".
    expiredLastTurns :: !(Set.Set PlayerId.PlayerId),
    -- | Every triggering of a OncePerGame ability; a sequence, since the limit COUNTS them.
    triggeredThisGame :: !(Seq.Seq AbilityTriggered.AbilityTriggered),
    -- | CR 702.192a: the names of the spells each player controlled that have resolved this game.
    resolvedNames :: !(Map.Map PlayerId.PlayerId (Set.Set CardName.CardName)),
    -- | CR 728.1 / 730.1a: the games that ended into this one, by turn, 0 for the one restarted.
    endedGames :: !(Map.Map Natural.Natural (Seq.Seq EndedGame.EndedGame))
  }
  deriving (Eq, Ord, Show)
