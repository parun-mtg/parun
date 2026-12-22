{-# LANGUAGE Safe #-}

module Parun.Types.TokenKinds where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Traversable as Traversable

-- | CR 614.1a: which of the cards Parun.Types.TokenPlus.Instead lists each
-- matched token becomes. Parametric in @card@ for Parun.Types.TokenR's reason.
data TokenKinds card
  = -- | One the row's controller chooses, "that many ... Cat ... or that many
    -- ... Dog" (Jinnie Fay, Jetmir's Second).
    OneOf (NonEmpty.NonEmpty card)
  | -- | Every one, "create one of each" (Academy Manufactor).
    EachOf (NonEmpty.NonEmpty card)
  deriving (Eq, Ord, Show)

instance Functor TokenKinds where
  fmap = Traversable.fmapDefault

instance Foldable TokenKinds where
  foldMap = Traversable.foldMapDefault

instance Traversable TokenKinds where
  traverse f kinds = case kinds of
    OneOf cards -> OneOf <$> traverse f cards
    EachOf cards -> EachOf <$> traverse f cards
