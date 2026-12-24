{-# LANGUAGE Safe #-}

-- What reading some text came to: every reading of it, and how far the words
-- were followed, which says where text with no reading stops.
module Parun.Oracle.Syntax.Attempt where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text

data Attempt a = MkAttempt
  { -- | The preferred first.
    readings :: [a],
    -- | How many characters were left at the furthest place any words were looked
    -- for, or 'maxBound' where none were. Lazy, so a reader who never asks does
    -- not pay for it.
    left :: Int
  }
  deriving (Eq, Show)

instance Semigroup (Attempt a) where
  a <> b = MkAttempt {readings = readings a <> readings b, left = min (left a) (left b)}

instance Monoid (Attempt a) where
  mempty = MkAttempt {readings = [], left = maxBound}

instance Functor Attempt where
  fmap f a = MkAttempt {readings = fmap f (readings a), left = left a}

instance Applicative Attempt where
  pure a = MkAttempt {readings = [a], left = maxBound}
  (<*>) = Monad.ap

instance Monad Attempt where
  a >>= f =
    let next = fmap f (readings a)
     in MkAttempt {readings = Foldable.concatMap readings next, left = Foldable.foldl' (\n b -> min n (left b)) (left a) next}

instance Applicative.Alternative Attempt where
  empty = mempty
  (<|>) = (<>)

instance Monad.MonadPlus Attempt

-- | What looking for words at the start of the text found.
at :: Text.Text -> [a] -> Attempt a
at t found = MkAttempt {readings = found, left = Text.length t}

-- | The rest of the text after these words.
strip :: Text.Text -> Text.Text -> Attempt Text.Text
strip prefix t = at t (foldMap pure (Text.stripPrefix prefix t))

-- | Each of these, no words being looked for.
each :: [a] -> Attempt a
each found = mempty {readings = found}

-- | The readings changed as a list, however far the words were followed.
among :: ([a] -> [b]) -> Attempt a -> Attempt b
among f a = MkAttempt {readings = f (readings a), left = left a}
