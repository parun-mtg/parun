{-# LANGUAGE Safe #-}

module Parun.Types.DrawCountRewrite where

-- | CR 121.2a / 614.1a: how a replacement rewrites an instruction to draw
-- cards, applied before any of the individual draws (CR 616.1g).
data DrawCountRewrite
  = -- | CR 614.1a: the row's controller and the instructed player each draw one card instead.
    EachDrawOne
  deriving (Bounded, Enum, Eq, Ord, Show)
