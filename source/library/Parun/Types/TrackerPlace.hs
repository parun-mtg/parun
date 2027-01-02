{-# LANGUAGE Safe #-}

module Parun.Types.TrackerPlace where

import qualified Data.Bifoldable as Bifoldable
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Bitraversable as Bitraversable
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable

-- | A place on the tracker printed on a card, which is no object (B-I-N-G-O,
-- Bucket List). Parametric in the player and the number: a PlayerRef and a
-- Quantity where a card names the place, a PlayerId and a Natural where an
-- object holds it, a PlayerRelation where a trigger watches it.
data TrackerPlace player number
  = -- | The place with this number on it.
    Numbered number
  | -- | The place with this word on it.
    Worded Text.Text
  | -- | This player's own place, holding where their counter is (Water Gun Balloon Game).
    OfPlayer player
  deriving (Eq, Ord, Show)

instance Functor (TrackerPlace player) where
  fmap = Traversable.fmapDefault

instance Foldable (TrackerPlace player) where
  foldMap = Traversable.foldMapDefault

instance Traversable (TrackerPlace player) where
  traverse = Bitraversable.bitraverse pure

instance Bifunctor.Bifunctor TrackerPlace where
  bimap = Bitraversable.bimapDefault

instance Bifoldable.Bifoldable TrackerPlace where
  bifoldMap = Bitraversable.bifoldMapDefault

instance Bitraversable.Bitraversable TrackerPlace where
  bitraverse onPlayer onNumber place = case place of
    Numbered number -> fmap Numbered (onNumber number)
    Worded word -> pure (Worded word)
    OfPlayer player -> fmap OfPlayer (onPlayer player)
