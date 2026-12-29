{-# LANGUAGE Safe #-}

module Parun.Types.AtMost where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Traversable as Traversable

-- | The payload of Parun.Types.Quantity's AtMost arm: a value and the limits it
-- may not exceed (Drain Life).
--
-- A NonEmpty of limits rather than nested pairs, because a limit naming nothing
-- that exists (a planeswalker's loyalty when the target is a player) imposes
-- nothing.
data AtMost quantity = MkAtMost
  { quantity :: quantity,
    limits :: NonEmpty.NonEmpty quantity
  }
  deriving (Eq, Ord, Show)

instance Functor AtMost where
  fmap = Traversable.fmapDefault

instance Foldable AtMost where
  foldMap = Traversable.foldMapDefault

instance Traversable AtMost where
  traverse f (MkAtMost inner caps) = MkAtMost <$> f inner <*> traverse f caps
