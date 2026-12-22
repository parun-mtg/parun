{-# LANGUAGE Safe #-}

module Parun.Types.KeepOneOfTop where

import qualified Data.Traversable as Traversable

-- | CR 614.1a: how many cards Parun.Types.DrawRewrite.KeepOneOfTopThenDraw looks
-- at, and where all but the one left on top go. Parametric in the count so a
-- walk over it is this type's Traversable.
data KeepOneOfTop quantity
  = -- | Aladdin's Lamp's "look at the top X cards of your library, put all but
    -- one of them on the bottom of your library in a random order".
    BottomOthers quantity
  | -- | Scion of Halaster's "look at the top two cards of your library. Put one
    -- of them into your graveyard and the other back on top of your library".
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
