{-# LANGUAGE Safe #-}

module Parun.Types.TokenPlus where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TokenKinds as TokenKinds

-- | CR 614.1a: what Parun.Types.TokenR's `plus` puts into the same creation
-- event, beside the matched tokens or in their place.
data TokenPlus card
  = -- | One more token for the whole event (Queen Allenal of Ruadach).
    One card
  | -- | One more per matched token (Chatterfang, Squirrel General).
    ThatMany card
  | -- | The matched tokens' lots become these cards' (Draconic Visitor).
    Instead (TokenKinds.TokenKinds card)
  | -- | CR 707.2: Instead, over a copy of the permanent this names in place of a written card.
    InsteadCopies (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)

instance Functor TokenPlus where
  fmap f plus = case plus of
    One card -> One (f card)
    ThatMany card -> ThatMany (f card)
    Instead kinds -> Instead (fmap f kinds)
    InsteadCopies copied -> InsteadCopies copied

instance Foldable TokenPlus where
  foldMap f plus = case plus of
    One card -> f card
    ThatMany card -> f card
    Instead kinds -> foldMap f kinds
    InsteadCopies _ -> mempty
