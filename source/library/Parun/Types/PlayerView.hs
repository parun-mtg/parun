{-# LANGUAGE Safe #-}

module Parun.Types.PlayerView where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Undoing as Undoing

-- | CR 400.2 / 724.4: everything one viewpoint (Parun.Types.Viewpoint) may see
-- of a game, and nothing else.
data PlayerView = MkPlayerView
  { -- | The seat whose view it is, "you" to whoever words it; Nothing for a
    -- viewpoint of no seat's, to which nobody is.
    viewer :: Maybe PlayerId.PlayerId,
    -- | CR 728.1 / 730.1a: which game of the match this is
    -- (MatchScope.gameNumber), whose turns `turn` counts.
    game :: Natural.Natural,
    turn :: Natural.Natural,
    -- | CR 103.8: whether the first turn has begun (not Parun.Engine.Turn.pregame),
    -- False while the players mulligan.
    begun :: Bool,
    phase :: Phase.Phase,
    -- | CR 500.1: the steps still scheduled this turn after `phase`, in
    -- order, as TurnRegisters.remaining.
    remaining :: Seq.Seq Phase.Phase,
    -- | CR 500.8 / 500.9: whether `phase` is an extra step or phase
    -- (Parun.Engine.PlayerView.extraStep).
    extra :: Bool,
    active :: PlayerId.PlayerId,
    priority :: Maybe PlayerId.PlayerId,
    -- | In turn order (Parun.Engine.Turn.turnOrder), departed seats included.
    seats :: [SeatView.SeatView],
    battlefield :: [ObjectView.ObjectView],
    -- | CR 702.26b: the phased-out permanents, which every seat sees though
    -- the game treats them as though they don't exist.
    phasedOut :: [ObjectView.ObjectView],
    -- | CR 408: what is face up in the command zone: emblems, dungeons,
    -- commanders, planes and schemes.
    command :: [ObjectView.ObjectView],
    -- | Top first, as TurnRegisters.stack.
    stack :: [ObjectView.ObjectView],
    -- | CR 508.1b: each attacking creature and what it attacks, as Combat.attackers.
    attackers :: Map.Map ObjectId.ObjectId AttackTarget.AttackTarget,
    -- | CR 509.1a: each blocked attacker and the creatures blocking it, as Combat.blockers.
    blockers :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId),
    -- | CR 508.1e / 702.22c: the attacking bands, each the two or more creatures of it still attacking (CR 702.22f).
    bands :: [Set.Set ObjectId.ObjectId],
    -- | CR 807.5: each parked Grand Melee turn's stack, top first, by its
    -- marker's number (GameState.parkedTurns).
    parkedStacks :: Map.Map Natural.Natural [ObjectView.ObjectView],
    -- | This turn's log entries the viewpoint witnessed (CR 400.2, 701.20a, 701.20e).
    witnessed :: [LoggedEvent.LoggedEvent],
    -- | The previous turn's log entries the viewpoint witnessed, for a client that
    -- last looked before that turn ended (CR 514.1's discard, for one).
    witnessedLastTurn :: [LoggedEvent.LoggedEvent],
    -- | CR 728.1 / 730.1a: the final turn, as the viewpoint witnessed it, of each
    -- game that ended into this one this turn or last (Turn.lately), whose
    -- end-of-game reveals (CR 708.9) it may have been asked nothing since.
    endedGames :: Seq.Seq EndedGame.EndedGame,
    -- | CR 726.1: who holds each crown.
    crowns :: Map.Map Crown.Crown PlayerId.PlayerId,
    -- | CR 727.1: who has the initiative.
    initiative :: Maybe PlayerId.PlayerId,
    -- | CR 732.1: day or night, Nothing until it first becomes either.
    daytime :: Maybe Daytime.Daytime,
    result :: Maybe Result.Result,
    -- | CR 734.1: why the seat's last action at priority or combat declaration
    -- was reversed, until it next chooses one (Bookkeeping.undone); Nothing for
    -- no seat.
    undone :: Maybe Undoing.Undoing
  }
  deriving (Eq, Show)
