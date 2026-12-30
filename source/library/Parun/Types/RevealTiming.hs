{-# LANGUAGE Safe #-}

module Parun.Types.RevealTiming where

-- | CR 121.8: when a draw-time reveal showed its card.
data RevealTiming
  = -- | CR 121.9: as the card was drawn.
    AsDrawn
  | -- | CR 121.8: once the spell became cast or the ability activated, face down until then.
    OnceCast
  deriving (Bounded, Enum, Eq, Ord, Show)
