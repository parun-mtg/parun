{-# LANGUAGE Safe #-}

module Parun.Types.TurnKind where

-- | CR 500.7 / 614.10: which turns a skip names or a turn count counts, or
-- which kind of turn is about to begin.
data TurnKind
  = -- | Any turn (CR 500.11); offered for a turn no effect created.
    AnyTurn
  | -- | A turn a spell or ability created (CR 500.7).
    ExtraTurn
  deriving (Bounded, Enum, Eq, Ord, Show)
