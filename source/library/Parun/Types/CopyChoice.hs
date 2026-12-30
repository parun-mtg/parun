{-# LANGUAGE Safe #-}

module Parun.Types.CopyChoice where

-- | What Parun.Types.OfferNamedCopy offers of the copies it makes.
data CopyChoice
  = -- | CR 707.12: the cast of one of them.
    CastOne
  | -- | CR 608.2d: one chosen, made a token (CR 111.1) or, an instant or sorcery, cast.
    ChooseThenTokenOrCast
  deriving (Bounded, Enum, Eq, Ord, Show)
