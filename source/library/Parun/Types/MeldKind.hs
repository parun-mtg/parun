{-# LANGUAGE Safe #-}

module Parun.Types.MeldKind where

-- | What made one permanent of a MeldSource's cards.
data MeldKind
  = -- | CR 701.42a: melded, its result the combined back face (CR 713.5c).
    Melded
  | -- | A card became the back face of the first, its result the double-faced card they make (Werewhat).
    CardBacked
  | -- | CardBacked, the first being a token (CR 111.3) and no card.
    TokenBacked
  deriving (Bounded, Enum, Eq, Ord, Show)
