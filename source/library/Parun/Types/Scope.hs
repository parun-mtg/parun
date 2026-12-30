{-# LANGUAGE Safe #-}

module Parun.Types.Scope where

import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.ZonePosition as ZonePosition

-- | What a Parun.Types.Count folds over. A mana pool is not an arm, being none
-- of CR 400.1's zones (CR 106.4): Parun.Types.ManaCount counts it.
data Scope keyword
  = InZone InZone.InZone
  | -- | CR 608.2i: effects that look back in time.
    InHistory (EventShape.EventShape keyword)
  | -- | CR 102.1: the PLAYERS the reference names; say "opponents" there, not by a filter atom.
    --
    -- A departed seat (CR 800.4a) counts only in a tally of what players did
    -- (CR 800.4i), or under PlayerRef.LostTheGame.
    OverPlayers PlayerRef.PlayerRef
  | -- | CR 400.7j: the objects the slot is bound to, wherever they are, read by BoundReading.
    --
    -- An arrival unrevealed in a hidden zone counts only where the tally asks
    -- nothing of characteristics (CR 701.9c).
    OverBound BoundReading.BoundReading SlotName.SlotName
  | -- | CR 401.2 / 404.1: the cards at this position of each named pile; none in an unordered zone.
    InPosition ZonePosition.ZonePosition InZone.InZone
  | -- | CR 500.12: the InZone's residents as this turn began, for the battlefield and hands alone.
    AsTurnBegan InZone.InZone
  | -- | CR 400.1: the objects in every zone; the Filter says which.
    Anywhere
  deriving (Eq, Ord, Show)
