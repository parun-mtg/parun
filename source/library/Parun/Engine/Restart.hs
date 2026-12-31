{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

-- | CR 104.3a: a player leaving while another question than their own
-- concession is pending. What the engine worked out ahead of a question -- who
-- answers it, what it offers, and all that is done with the answer -- was read
-- off the board they were on, so the question is not mended but come to again:
-- a scope is run anew from the board it began on, once they have left it, the
-- answers given in it so far given again. A scope begins where the engine
-- reads everything it needs off the board, so nothing older reaches past it.
module Parun.Engine.Restart where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), (|>))
import qualified Data.Sequence as Seq
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.KindOf as KindOf
import qualified Parun.Engine.Offered as Offered
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PromptKind as PromptKind
import qualified Parun.Types.Response as Response

-- | An answer given in a scope: whose choice it was, Nothing for chance, and
-- what kind of question it answered.
type Given = (Maybe PlayerId.PlayerId, PromptKind.PromptKind, Response.Response)

-- | A scope whose questions, but those a scope inside it covers, are come to
-- again from its start.
from :: Game.Type.Game a -> Game.Type.Game a
from = scoped (Applicative.<|>) Seq.empty

-- | A scope covering every question asked in it, those of scopes inside it
-- too: one that keeps what it read at its start to put back (CR 734.1).
whole :: Game.Type.Game a -> Game.Type.Game a
whole = scoped (\_ start -> start) Seq.empty

-- | `whole`, for what a player does: `absent` once they have left the game.
forPlayer :: PlayerId.PlayerId -> a -> Game.Type.Game a -> Game.Type.Game a
forPlayer pid absent body = whole $ do
  playing <- State.gets (Foldable.elem pid . Game.stillPlaying)
  if playing then body else pure absent

-- | A scope come to again as `instead`, from its start, once a player has left.
orElse :: Game.Type.Game a -> Game.Type.Game a -> Game.Type.Game a
orElse instead = overAgain (\gs again -> again Applicative.<|> Just (gs, State.runStateT instead))

-- | A body cut short where a player leaving ends its game (CR 104.1): nothing
-- is left to ask.
untilDecided :: Game.Type.Game () -> Game.Type.Game ()
untilDecided =
  let cut on gs = if Maybe.isJust (GameState.result gs) then pure ((), gs) else on gs
   in overAgain (\_ -> fmap (Bifunctor.second cut))

-- | Where each of a body's own questions goes back to, changed by `f`, told the
-- board the body began on. A subgame's questions go back inside it (CR 730.1a).
overAgain :: (GameState.GameState -> Maybe (GameState.GameState, GameState.GameState -> Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState)) -> Maybe (GameState.GameState, GameState.GameState -> Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState))) -> Game.Type.Game a -> Game.Type.Game a
overAgain f body = State.StateT $ \gs ->
  let go program = case program of
        Program.Return outcome -> Program.Return outcome
        Program.Then asked again k -> Program.Then asked (if own asked then f gs (Program.rerun go again) else again) (go . k)
   in go (State.runStateT body gs)

-- | Whether a question is the game's it is asked in, not a subgame's.
own :: Asked.Asked g r -> Bool
own = Foldable.null . Asked.enclosing

-- | A scope, `covering` choosing between where a question of its own already
-- goes back to and the scope's start, `given` again the answers from before.
--
-- Each is the next question's for as long as it is of one kind, for one
-- player, and on offer still; from the first that is not, every question is
-- asked. One of a player who has left, or of chance no longer asked for, is
-- passed over.
--
-- A subgame played in the scope is not played again: a question after it goes
-- back only where a scope inside this one says.
scoped :: (forall b. Maybe b -> Maybe b -> Maybe b) -> Seq.Seq Given -> Game.Type.Game a -> Game.Type.Game a
scoped covering earlier body = State.StateT $ \gs ->
  let go given left program = case program of
        Program.Return outcome -> Program.Return outcome
        Program.Then asked again k
          | not (own asked) -> Program.Then asked again k
          | Just (answer, rest) <- fitting asked left -> go (given |> gave asked answer) rest (k answer)
          | otherwise -> Program.Then asked (covering (Program.rerun (go given Seq.empty) again) (Just (gs, State.runStateT (scoped covering given body)))) (\answer -> let next = given |> gave asked answer in seq next (go next Seq.empty (k answer)))
   in go Seq.empty earlier (State.runStateT body gs)

gave :: Asked.Asked g r -> r -> Given
gave asked answer = (AskedOf.subjectOf (Asked.prompt asked), KindOf.promptKindOf (Asked.prompt asked), Replay.encode (Asked.prompt asked) answer)

-- | The answer given before that this question takes again, and those after it.
fitting :: Asked.Asked GameState.GameState r -> Seq.Seq Given -> Maybe (r, Seq.Seq Given)
fitting asked given = case Seq.viewl given of
  Seq.EmptyL -> Nothing
  (subject, kind, response) :< rest ->
    let prompt = Asked.prompt asked
        fits = do
          Monad.guard (subject == AskedOf.subjectOf prompt && kind == KindOf.promptKindOf prompt)
          answer <- Replay.decode prompt response
          Monad.guard (Offered.withinOffer prompt answer)
          pure (answer, rest)
        passed = maybe (kind /= PromptKind.Concede) (\pid -> Foldable.notElem pid (Game.stillPlaying (Asked.game asked))) subject
     in fits Applicative.<|> (Monad.guard passed *> fitting asked rest)

-- | The seat a concession question asks, at any depth, which a host can ask
-- again as that seat leaves (Program.foldProgramResuming).
conceding :: Asked.Asked g r -> Maybe PlayerId.PlayerId
conceding asked = case Asked.prompt asked of
  Prompt.Concede pid -> Just pid
  _ -> Nothing

-- | The program suspended on `asked` once `pid` has conceded there (CR 104.3a):
-- gone back to where it says, the player out of the game that asked, one inside
-- the games `asked` is in. Event groups go on from those since, so a log read as
-- far as `asked` tells what follows from what it told (Parun.Web.Log.unseen).
leaving :: PlayerId.PlayerId -> Asked.Asked GameState.GameState b -> (GameState.GameState, GameState.GameState -> Program.Program (Asked.Asked GameState.GameState) a) -> Program.Program (Asked.Asked GameState.GameState) a
leaving pid asked (start, on) =
  let nested :: Asked.Asked GameState.GameState r -> Asked.Asked GameState.GameState r
      since bookkeeping = bookkeeping {Bookkeeping.nextEventGroup = Bookkeeping.nextEventGroup (GameState.bookkeeping (Asked.game asked))}
      nested question = question {Asked.enclosing = Asked.enclosing asked <> Asked.enclosing question}
   in Program.mapProgram nested (State.execStateT (forPlayer pid () (Departure.leaveGame Departure.Type.Conceded pid)) (Game.overBookkeeping since start)) >>= on
