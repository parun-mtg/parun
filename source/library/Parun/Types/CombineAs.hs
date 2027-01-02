{-# LANGUAGE Safe #-}

module Parun.Types.CombineAs where

-- | What Parun.Types.Combine's card is to the permanent it joins.
data CombineAs
  = -- | Augment: it covers the host's left half (docs/decisions/what-a-host-and-its-augment-card-become.md).
    Augmenting
  | -- | It becomes the host's back face, which has nightbound (Werewhat).
    NightboundBack
  deriving (Bounded, Enum, Eq, Ord, Show)
