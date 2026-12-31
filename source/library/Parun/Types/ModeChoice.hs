{-# LANGUAGE Safe #-}

module Parun.Types.ModeChoice where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.EventGroup as EventGroup

-- | CR 700.2b: when a mode of an ability was chosen, as far as a
-- Parun.Types.ModeMemory asks.
data ModeChoice = MkModeChoice
  { -- | CR 500: the turn's number.
    turn :: Natural.Natural,
    -- | CR 506.1: the combat phase, by the group its first step began in; Nothing outside one.
    combat :: Maybe EventGroup.EventGroup
  }
  deriving (Eq, Ord, Show)
