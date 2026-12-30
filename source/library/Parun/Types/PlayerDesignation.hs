{-# LANGUAGE Safe #-}

module Parun.Types.PlayerDesignation where

-- | A designation A PLAYER can have for the rest of the game, with no rules
-- meaning of its own (CR 702.131c, 702.195b). Any number of players may have
-- one at once, so each carries their own set (Player.designations).
--
-- Parun.Types.Designation is the PERMANENT's version, whose marks last until
-- the permanent leaves the battlefield. A designation one player has at a time
-- (CR 726.3) is GameState.crowns'.
data PlayerDesignation
  = -- | CR 702.131c: the city's blessing, which CR 702.131a\/b's ascend sets.
    CitysBlessing
  | -- | CR 702.195b: an enduring story, which CR 702.195a's storied sets.
    EnduringStory
  deriving (Bounded, Enum, Eq, Ord, Show)
