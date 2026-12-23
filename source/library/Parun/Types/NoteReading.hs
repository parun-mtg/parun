{-# LANGUAGE Safe #-}

module Parun.Types.NoteReading where

import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 607.2e: which number noted for its source Parun.Types.Quantity's
-- NotedNumber reads. An undefined one (CR 607.5a) answers nothing.
data NoteReading
  = -- | The number last noted (Noted.NotedNumber; Sigarda's Splendor).
    Latest
  | -- | CR 607.1: the running total for the one player named (Noted.NotedTally; Soulgorger Orgg).
    TotalFor PlayerRef.PlayerRef
  | -- | The greatest number noted this turn (TurnRegisters.notedThisTurn; Bell Borca, Spectral Sergeant).
    GreatestThisTurn
  deriving (Eq, Ord, Show)
