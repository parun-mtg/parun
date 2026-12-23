{-# LANGUAGE Safe #-}

-- CR 608.2f: coins and dice thrown at once, settled step by step together.
module Parun.Engine.Throwing where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.ThrownBeside as ThrownBeside

-- | Every throw of one instruction, given in CR 101.4's APNAP order: all land,
-- then all are offered to be thrown again, then all choose what is kept, then
-- all are finished (CR 608.2f, 706.2b). Krark's Thumb's rulings: "you will know
-- the results of all simultaneous flips before choosing which to ignore", an
-- opponent's included. The scenarios
-- coin/cr-608-2f-two-headed-giant-s-coins-all-land-before-krark-s-thumb-s-owner-keeps-one
-- and dice/cr-608-2f-every-player-s-die-lands-before-a-reroll-is-offered prove it.
together :: [Game.Game (LandedThrow.LandedThrow a)] -> Game.Game [a]
together throws = do
  landed <- sequenceA throws
  offered <- offering (Map.fromList (zip [0 :: Int ..] landed))
  kept <- stepping (fmap (\throw -> (LandedThrow.showing throw, LandedThrow.keep throw)) (Map.elems offered))
  fmap (fmap snd) (stepping kept)

-- | One throw on its own, inside whatever is being thrown: `together` for one,
-- the throws made beside the outer one still shown.
alone :: LandedThrow.LandedThrow a -> Game.Game a
alone landed = do
  (_, offered) <- LandedThrow.offers landed
  (_, finish) <- LandedThrow.keep offered
  fmap snd finish

-- | Each throw's offers in order, begun again whenever one is taken, since what
-- it came up may change the others' minds (CR 101.4d), until none is taken with
-- the throws as they stand.
offering :: Map.Map Int (LandedThrow.LandedThrow a) -> Game.Game (Map.Map Int (LandedThrow.LandedThrow a))
offering =
  let go quiet throws = case Map.lookupMin (Map.withoutKeys throws quiet) of
        Nothing -> pure throws
        Just (index, throw) -> do
          (taken, throw') <- beside (fmap LandedThrow.showing (Map.elems (Map.delete index throws))) (LandedThrow.offers throw)
          go (if taken then Set.singleton index else Set.insert index quiet) (Map.insert index throw' throws)
   in go Set.empty

-- | One step of each throw in turn, each beside the others as they then stand.
stepping :: [(ThrownBeside.ThrownBeside, Game.Game (ThrownBeside.ThrownBeside, b))] -> Game.Game [(ThrownBeside.ThrownBeside, b)]
stepping =
  let go done waiting = case waiting of
        [] -> pure (List.reverse done)
        (_, step) : rest -> do
          after <- beside (fmap fst (List.reverse done) <> fmap fst rest) step
          go (after : done) rest
   in go []

-- | Run a step with these throws shown beside it (Scratch.thrownBeside),
-- restored on the way out.
beside :: [ThrownBeside.ThrownBeside] -> Game.Game a -> Game.Game a
beside others step = do
  previous <- State.gets (Scratch.thrownBeside . GameState.scratch)
  let set shown = State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.thrownBeside = shown}})
  set (Seq.fromList others)
  result <- step
  set previous
  pure result

-- | Run an act of throwing with the member it is for named to the questions it
-- asks (Scratch.thrownFor), restored on the way out. A payment or activation
-- made inside one runs with Nothing, its questions being about something else.
throwingFor :: Maybe Recipient.Recipient -> Game.Game a -> Game.Game a
throwingFor member act = do
  previous <- State.gets (Scratch.thrownFor . GameState.scratch)
  let set shown = State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.thrownFor = shown}})
  set member
  result <- act
  set previous
  pure result

-- | A whole throw made for one member: each step run under `throwingFor`, and
-- each result shown as the member's.
belonging :: Maybe Recipient.Recipient -> LandedThrow.LandedThrow a -> LandedThrow.LandedThrow a
belonging member throw =
  let tagged shown = shown {ThrownBeside.results = fmap (Bifunctor.first (const member)) (ThrownBeside.results shown)}
   in LandedThrow.MkLandedThrow
        { LandedThrow.showing = tagged (LandedThrow.showing throw),
          LandedThrow.offers = throwingFor member (fmap (fmap (belonging member)) (LandedThrow.offers throw)),
          LandedThrow.keep = throwingFor member (fmap (Bifunctor.bimap tagged (throwingFor member . fmap (Bifunctor.first tagged))) (LandedThrow.keep throw))
        }
