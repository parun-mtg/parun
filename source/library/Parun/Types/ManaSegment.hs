{-# LANGUAGE Safe #-}

module Parun.Types.ManaSegment where

import qualified Parun.Types.GameState as GameState

-- | A stretch of a CR 605.3a mana window that one activation wrote, between two
-- states; a nested activation owns its own.
--
-- No codec: a payment in flight is never serialised.
data ManaSegment = MkManaSegment
  { -- | The activation that wrote it, by index into Parun.Types.ManaWindow.activated.
    activation :: Int,
    -- | The state it began on.
    opened :: GameState.GameState,
    -- | The state it ended on.
    closed :: GameState.GameState
  }
