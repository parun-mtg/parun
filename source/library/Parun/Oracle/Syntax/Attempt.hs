{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

-- What reading some text came to: every reading of it, and how far the words
-- were followed, which says where text with no reading stops.
module Parun.Oracle.Syntax.Attempt where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text

-- | Told what to do with a reading, given how to go on to the next, and what to
-- do after the last. The number passed along is how many characters were left at
-- the furthest place any words were looked for so far, 'maxBound' where none
-- were, or 'unasked': nothing is kept of a way that failed.
newtype Attempt a = MkAttempt {run :: forall r. (a -> (Int -> r) -> Int -> r) -> (Int -> r) -> Int -> r}

instance Semigroup (Attempt a) where
  a <> b = MkAttempt $ \found end -> run a found (run b found end)

instance Monoid (Attempt a) where
  mempty = MkAttempt $ \_ end -> end

instance Functor Attempt where
  fmap f a = MkAttempt $ \found -> run a (found . f)

instance Applicative Attempt where
  pure a = MkAttempt $ \found -> found a
  (<*>) = Monad.ap

instance Monad Attempt where
  a >>= f = MkAttempt $ \found -> run a (\x -> run (f x) found)

instance Applicative.Alternative Attempt where
  empty = mempty
  (<|>) = (<>)

instance Monad.MonadPlus Attempt

-- | In place of a number of characters where a reader never asks, and so does not
-- pay for it.
unasked :: Int
unasked = -1

-- | The preferred first.
readings :: Attempt a -> [a]
readings a = run a (\x next n -> x : next n) (const []) unasked

-- | How many characters were left at the furthest place any words were looked
-- for, or 'maxBound' where none were.
left :: Attempt a -> Int
left = snd . gathered

-- | 'readings' and 'left'.
gathered :: Attempt a -> ([a], Int)
gathered a = run a (\x next n -> let (xs, m) = next n in (x : xs, m)) ((,) []) maxBound

-- | These readings, the words having been followed so far.
reached :: [a] -> Int -> Attempt a
reached found m = MkAttempt $ \give end n -> Foldable.foldr give (\k -> end (if k < 0 then k else min k m)) found n

-- | What looking for words at the start of the text found.
at :: Text.Text -> [a] -> Attempt a
at t found = reached found (Text.length t)

-- | None of these where it is known there is no reading, unless how far the words
-- are followed is asked.
unless :: Bool -> Attempt a -> Attempt a
unless hopeless a = MkAttempt $ \give end n -> if n < 0 && hopeless then end n else run a give end n

-- | The rest of the text after these words.
strip :: Text.Text -> Text.Text -> Attempt Text.Text
strip prefix t = at t (foldMap pure (Text.stripPrefix prefix t))

-- | Each of these, no words being looked for.
each :: [a] -> Attempt a
each found = MkAttempt $ \give end -> Foldable.foldr give end found

-- | The readings changed as a list, however far the words were followed.
among :: ([a] -> [b]) -> Attempt a -> Attempt b
among f = changed f id

-- | How far the words were followed changed, where any were looked for.
measured :: (Int -> Int) -> Attempt a -> Attempt a
measured = changed id

changed :: ([a] -> [b]) -> (Int -> Int) -> Attempt a -> Attempt b
changed f g a = MkAttempt $ \give end n ->
  if n < 0
    then run (each (f (readings a))) give end n
    else let (xs, m) = gathered a in run (reached (f xs) (if m == maxBound then m else g m)) give end n

-- | The first, and the second only where the first has no reading.
orElse :: Attempt a -> Attempt a -> Attempt a
orElse a b = MkAttempt $ \give end n ->
  if n < 0
    then case readings a of
      [] -> run b give end n
      xs -> run (each xs) give end n
    else let (xs, m) = gathered a in run (reached xs m <> if Foldable.null xs then b else mempty) give end n
