{-# LANGUAGE Safe #-}

module Parun.Types.Sitting where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Pilot as Pilot

-- | Who played a seat of a recorded game from one answer until the next
-- sitting's.
data Sitting = MkSitting
  { -- | How many of the timeline's entries came before it.
    from :: Natural.Natural,
    pilot :: Pilot.Pilot
  }
  deriving (Eq, Ord, Show)
