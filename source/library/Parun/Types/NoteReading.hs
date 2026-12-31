{-# LANGUAGE Safe #-}

module Parun.Types.NoteReading where

import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 607.2e: which number noted for its source is read. An undefined one
-- (CR 607.5a) answers nothing.
data NoteReading
  = -- | The number last noted (Noted.NotedNumbers).
    Latest
  | -- | CR 607.1: the running total for the one player named (Noted.NotedNumbers).
    TotalFor PlayerRef.PlayerRef
  | -- | The greatest number noted this turn (TurnRegisters.notedThisTurn).
    GreatestThisTurn
  deriving (Eq, Ord, Show)
