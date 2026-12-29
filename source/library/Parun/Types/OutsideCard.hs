{-# LANGUAGE Safe #-}

module Parun.Types.OutsideCard where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 400.11c \/ 730.4: one card a wish may reach, from either of the two
-- places outside the game it can come from. The two are not
-- indistinguishable: which zone the card leaves decides which main-game
-- abilities trigger (CR 730.4a), so the player chooses between them.
data OutsideCard
  = -- | CR 103.2a's sideboard pool, named by its printing the way
    -- Parun.Engine.Event.Outside.bringInto's existing prompt already does.
    InPool PrintingId.PrintingId
  | -- | CR 730.4's main game, seen from inside a subgame as
    -- GameState.outsideObjects -- named by the id the card has out there, since
    -- that is the only handle the outer frame needs to apply the departure when
    -- the subgame ends.
    InAnotherGame ObjectId.ObjectId
  deriving (Eq, Ord, Show)
