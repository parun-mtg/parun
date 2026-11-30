{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.TurnKind where

import qualified Data.Data as Data

-- | CR 500.7 / 614.10: which turns a whole-turn skip names or a turn count
-- counts, or which kind of turn Parun.Engine.Engine offers up as one would
-- begin.
data TurnKind
  = -- | Any turn (CR 500.11); offered for a turn no effect created.
    AnyTurn
  | -- | A turn a spell or ability created (CR 500.7).
    ExtraTurn
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
