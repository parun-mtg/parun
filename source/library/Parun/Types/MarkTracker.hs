{-# LANGUAGE Safe #-}

module Parun.Types.MarkTracker where

import qualified Data.Traversable as Traversable
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.TrackerPlace as TrackerPlace

-- | The place on the source's tracker to mark, each named player's for a
-- player's place, and the number it is to hold: 0 is unmarked, and one more mark
-- is one more than Quantity.Tracked reads there.
data MarkTracker quantity = MkMarkTracker
  { place :: TrackerPlace.TrackerPlace PlayerRef.PlayerRef quantity,
    value :: quantity
  }
  deriving (Eq, Ord, Show)

instance Functor MarkTracker where
  fmap = Traversable.fmapDefault

instance Foldable MarkTracker where
  foldMap = Traversable.foldMapDefault

instance Traversable MarkTracker where
  traverse f (MkMarkTracker at number) = MkMarkTracker <$> traverse f at <*> f number
