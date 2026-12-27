{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

-- The one loop every answerer plugs into: a prompt is routed to the
-- answerer for its seat, observers watch it either side of the answer, and a
-- game is stepped until it ends or its caller says stop.
module Parun.Engine.Driver where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Limit as Limit
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView.Type
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Viewpoint as Viewpoint

-- | A prompt whose seat has an answerer goes to it; every other prompt, chance
-- included, goes to the fallback.
bySeat :: Map.Map PlayerId.PlayerId (Answerer.Answerer (Asked.Asked GameState.GameState) m) -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> Answerer.Answerer (Asked.Asked GameState.GameState) m
bySeat seats fallback = Answerer.MkAnswerer $ \asked ->
  let answerer = Maybe.fromMaybe fallback (AskedOf.deciderOf (Asked.prompt asked) >>= (\x -> Map.lookup x seats))
   in Answerer.unwrap answerer asked

-- | CR 400.2 / 724.4: a prompt some seat decides goes to `answerer` as that
-- seat may see it, never the whole game; every other prompt, chance
-- included, goes to the fallback. Parun.PlayerViewSpec's "CR 400.2 a seat
-- answers from its own view" is the proof.
seated :: Answerer.Answerer (Asked.Asked PlayerView.Type.PlayerView) m -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> Answerer.Answerer (Asked.Asked GameState.GameState) m
seated answerer fallback = Answerer.MkAnswerer $ \asked -> case AskedOf.deciderOf (Asked.prompt asked) of
  Just seat -> Answerer.unwrap answerer (Asked.mapGames (PlayerView.viewFor (Viewpoint.Seat seat)) asked)
  Nothing -> Answerer.unwrap fallback asked

-- | Every observer's before, in order, then the answer, then every observer's
-- after, in order.
ask :: (Monad m) => [Observer.Observer m] -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> Asked.Asked GameState.GameState r -> m r
ask observers answerer asked = do
  Foldable.traverse_ (\observer -> Observer.before observer asked) observers
  answer <- Answerer.unwrap answerer asked
  Foldable.traverse_ (\observer -> Observer.after observer asked answer) observers
  pure answer

-- | How a game's prompts are answered in turn: each once
-- (Program.foldProgramM), or some asked again (Program.foldProgramResuming).
type Fold m = forall a. (forall r. Asked.Asked GameState.GameState r -> m r) -> Program.Program (Asked.Asked GameState.GameState) a -> m a

-- | A whole game, from setup to its result, its prompts answered through
-- `fold`, each player in `orders` starting at that graveyard order (CR 404.3)
-- and every other at Indifferent, under the host's `limits`, its log opening
-- on the player `picked` at random to choose the starting player, if one was
-- (CR 103.1).
match :: (Monad m) => Fold m -> [Observer.Observer m] -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> GameSettings.GameSettings -> Limits.Limits -> Map.Map PlayerId.PlayerId GraveyardOrder.GraveyardOrder -> Maybe PlayerId.PlayerId -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> m (Result.Result, GameState.GameState)
match fold observers answerer settings limits orders picked matchup =
  fold (ask observers answerer) (State.runStateT (Engine.playFrom matchup) (pickedToChoose picked (Map.foldrWithKey Game.setGraveyardOrder (Limit.under limits (Setup.gameWith settings (fmap fst matchup))) orders)))

-- | CR 103.1: the game's log opening on the player picked at random to
-- choose the starting player, if one was.
pickedToChoose :: Maybe PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
pickedToChoose = maybe id (Event.recordEvent . GameEvent.PickedToChooseStarter)

-- | Whole steps (CR 500.1) from a state, until the game has a result, the
-- budget is spent, or the predicate holds. In Grand Melee the budget counts
-- Engine.runStep's units instead (CR 807.4b).
drive :: (Monad m) => [Observer.Observer m] -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> Natural.Natural -> (GameState.GameState -> m Bool) -> GameState.GameState -> m GameState.GameState
drive observers answerer budget stop gs = do
  stopping <- stop gs
  if budget == 0 || Maybe.isJust (GameState.result gs) || stopping
    then pure gs
    else do
      (_, next) <- Engine.runGameAsked (ask observers answerer) gs Engine.runStep
      drive observers answerer (budget - 1) stop next
