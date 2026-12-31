{-# LANGUAGE Safe #-}

module Parun.Types.ChoosePlayerAtRandom where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2c: which players randomness picks among (CR 701.9b), read against
-- CR 109.5's "you", and where the pick is bound.
data ChoosePlayerAtRandom = MkChoosePlayerAtRandom
  { scope :: PlayerScope.PlayerScope,
    slot :: SlotName.SlotName,
    -- | Players left out of the pick; a reference naming nobody excludes nobody.
    excluding :: Maybe PlayerRef.PlayerRef,
    -- | Narrows the pick to the players this holds for, PlayerRef.Candidate read as each.
    whose :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
