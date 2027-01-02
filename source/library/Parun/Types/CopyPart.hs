{-# LANGUAGE Safe #-}

module Parun.Types.CopyPart where

-- | What of a card Parun.Types.CopyOriginal's random pick becomes a token.
data CopyPart
  = -- | The card.
    Whole
  | -- | CR 709.5b: one of its halves alone, chosen by the effect's controller.
    OneHalf
  | -- | CR 111.1: none of it, but a token it creates, chosen by the effect's controller and no copy.
    --
    -- (docs/decisions/which-tokens-a-card-creates.md)
    CreatedToken
  deriving (Bounded, Enum, Eq, Ord, Show)
