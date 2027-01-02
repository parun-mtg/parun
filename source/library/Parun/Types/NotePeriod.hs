{-# LANGUAGE Safe #-}

module Parun.Types.NotePeriod where

-- | When a player made the notes read: each period's are kept apart.
data NotePeriod
  = -- | CR 905.2b: during the draft (Player.draftNotes).
    Draft
  | -- | During this game (Player.gameNotes and Player.secretNotes).
    Game
  deriving (Bounded, Enum, Eq, Ord, Show)
