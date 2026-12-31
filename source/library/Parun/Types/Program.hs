{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

module Parun.Types.Program where

import Control.Monad ((>=>))
import qualified Data.Bifunctor as Bifunctor
import qualified Parun.Types.GameState as GameState

-- | An operational (free) monad over an instruction functor 'instr'.
-- 'Then i again k' suspends on instruction 'i' and resumes with continuation
-- 'k', or, where a player leaves meanwhile, runs `again`: the game as it stood
-- where the program goes back to, and how it goes on from there once they have
-- left (Parun.Engine.Restart).
data Program instr a where
  Return :: a -> Program instr a
  Then :: instr b -> Maybe (GameState.GameState, GameState.GameState -> Program instr a) -> (b -> Program instr a) -> Program instr a

instance Functor (Program instr) where
  fmap f program = case program of
    Return a -> Return (f a)
    Then i again k -> Then i (rerun (fmap f) again) (fmap f . k)

instance Applicative (Program instr) where
  pure = Return
  pf <*> px = do
    f <- pf
    fmap f px

instance Monad (Program instr) where
  program >>= f = case program of
    Return a -> f a
    Then i again k -> Then i (rerun (>>= f) again) (k >=> f)

prompt :: instr a -> Program instr a
prompt i = Then i Nothing Return

-- | Where a program goes back to, what it goes on with changed by `f`.
rerun :: (Program instr a -> Program instr2 b) -> Maybe (GameState.GameState, GameState.GameState -> Program instr a) -> Maybe (GameState.GameState, GameState.GameState -> Program instr2 b)
rerun f = fmap (Bifunctor.second (f .))

-- Rewrite every instruction a program suspends on, leaving the control flow
-- alone. A natural transformation of the instruction functor, so it cannot see
-- or change an answer.
mapProgram :: (forall b. instr b -> instr2 b) -> Program instr a -> Program instr2 a
mapProgram f program = case program of
  Return a -> Return a
  Then i again k -> Then (f i) (rerun (mapProgram f) again) (mapProgram f . k)

foldProgram :: (forall b. instr b -> b) -> Program instr a -> a
foldProgram answer program = case program of
  Return a -> a
  Then i _ k -> foldProgram answer (k (answer i))

foldProgramM :: (Monad m) => (forall b. instr b -> m b) -> Program instr a -> m a
foldProgramM answer program = case program of
  Return a -> pure a
  Then i _ k -> do
    b <- answer i
    foldProgramM answer (k b)

-- | 'foldProgramM', where an answer can be given up as a player leaves, whom
-- `catching` names. Each instruction `keyOf` keys is kept, with the program as
-- it stood suspended on it, while only keyed instructions follow: with the
-- player's kept, the program suspends on it again, those kept after it
-- forgotten. Otherwise the program goes back where the instruction given up
-- says, `leaving` taking the player out there, or goes to `lost` where it says
-- nothing. Nothing is undone but what `catching` restores of the base monad.
-- (Parun.RemoteSeatSpec's game of three on the clocks)
foldProgramResuming :: (Monad m, Eq k) => (forall b. instr b -> Maybe k) -> (forall b c. k -> instr b -> (GameState.GameState, GameState.GameState -> Program instr c) -> m (Program instr c)) -> (forall b. m b -> (k -> m b) -> m b) -> (forall b. k -> m b) -> (forall b. instr b -> m b) -> Program instr a -> m a
foldProgramResuming keyOf leaving catching lost answer =
  let go kept program = case program of
        Return a -> pure a
        Then i again k -> do
          answered <- catching (fmap (Right . k) (answer i)) (pure . Left)
          case answered of
            -- Evaluated at each instruction: put off, it would hold every
            -- program the fold has been through.
            Right rest -> let now = foldMap (\key -> (key, program) : kept) (keyOf i) in seq now (go now rest)
            Left key -> case dropWhile ((/= key) . fst) kept of
              (_, asked) : earlier -> go earlier asked
              [] -> maybe (lost key) (leaving key i >=> go []) again
   in go []
