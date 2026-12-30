{-# LANGUAGE Safe #-}

module Parun.Types.KeepOneOfTop where

import qualified Data.Traversable as Traversable

-- | CR 614.1a: how many cards Parun.Types.DrawRewrite.KeepOneOfTopThenDraw
-- looks at, and where all but the one left on top go.
data KeepOneOfTop quantity
  = -- | Looks at this many, the others going on the bottom in a random order (Aladdin's Lamp).
    BottomOthers quantity
  | -- | Looks at two, the other going into the graveyard (Scion of Halaster).
    GraveyardOther
  deriving (Eq, Ord, Show)

instance Functor KeepOneOfTop where
  fmap = Traversable.fmapDefault

instance Foldable KeepOneOfTop where
  foldMap = Traversable.foldMapDefault

instance Traversable KeepOneOfTop where
  traverse f keep = case keep of
    BottomOthers quantity -> BottomOthers <$> f quantity
    GraveyardOther -> pure GraveyardOther
