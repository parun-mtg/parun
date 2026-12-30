{-# LANGUAGE Safe #-}

module Parun.Types.MulliganDecision where

-- | CR 103.5: a player's per-round mulligan declaration.
data MulliganDecision
  = Mulligan
  | Keep
  deriving (Bounded, Enum, Eq, Ord, Show)
