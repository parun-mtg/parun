{-# LANGUAGE Safe #-}

module Parun.Types.OutsideCard where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 400.11c \/ 730.4: one card a wish may reach, from either place outside
-- the game. Which zone it leaves decides which main-game abilities trigger
-- (CR 730.4a), so the player chooses between them.
data OutsideCard
  = -- | CR 103.2a: a card of the sideboard, by its printing.
    InPool PrintingId.PrintingId
  | -- | CR 730.4: a card of the main game, by its id there (GameState.outsideObjects).
    InAnotherGame ObjectId.ObjectId
  deriving (Eq, Ord, Show)
