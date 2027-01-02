{-# LANGUAGE Safe #-}

module Parun.Types.TrackerPlace where

import qualified Data.Text as Text
import qualified Data.Traversable as Traversable

-- | A place on the tracker printed on a card, which is no object (B-I-N-G-O,
-- Bucket List). Parametric in the number, a Quantity where a card names the
-- place and a Natural where an object holds it.
data TrackerPlace number
  = -- | The place with this number on it.
    Numbered number
  | -- | The place with this word on it.
    Worded Text.Text
  deriving (Eq, Ord, Show)

instance Functor TrackerPlace where
  fmap = Traversable.fmapDefault

instance Foldable TrackerPlace where
  foldMap = Traversable.foldMapDefault

instance Traversable TrackerPlace where
  traverse f place = case place of
    Numbered number -> fmap Numbered (f number)
    Worded word -> pure (Worded word)
