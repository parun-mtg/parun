{-# LANGUAGE Safe #-}

module Parun.Types.TokenPlus where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TokenKinds as TokenKinds

-- | What Parun.Types.TokenR's `plus` puts into a token creation (CR 614.1a): a
-- lot of this card in the SAME creation event, beside the matched tokens or in
-- their place.
--
-- Parametric in @card@ for Parun.Types.TokenR's reason.
data TokenPlus card
  = -- | "those tokens plus a 1/1 white Soldier creature token" (Queen Allenal of
    -- Ruadach): one more token for the whole event.
    One card
  | -- | "those tokens plus that many 1/1 green Squirrel creature tokens"
    -- (Chatterfang, Squirrel General): one more per matched token.
    ThatMany card
  | -- | "that many 5/5 red Dragon creature tokens with flying are created
    -- instead" (Draconic Visitor): the matched tokens' lots become these cards'.
    Instead (TokenKinds.TokenKinds card)
  | -- | "that many tokens that are copies of equipped creature" instead
    -- (Mirrormind Crown, CR 707.2): Instead, over a copy of the permanent this
    -- names in place of a written card.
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
