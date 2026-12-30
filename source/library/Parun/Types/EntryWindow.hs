{-# LANGUAGE Safe #-}

module Parun.Types.EntryWindow where

-- | How far back Parun.Types.Filter's EnteredThisTurn looks for the candidate's
-- arrival (Parun.Types.EnteredZone's `window`).
data EntryWindow
  = -- | CR 608.2i: the turn in progress, TurnRegisters.events.
    ThisTurn
  | -- | CR 608.2i: every turn since the perspective's own last turn ended (Game.ownLastTurn).
    SinceOwnLastTurn
  | -- | CR 506.1 / 511.3: the combat phase in progress (Turn.eventsThisCombat).
    ThisCombat
  deriving (Bounded, Enum, Eq, Ord, Show)
