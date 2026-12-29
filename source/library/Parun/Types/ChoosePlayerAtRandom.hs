{-# LANGUAGE Safe #-}

module Parun.Types.ChoosePlayerAtRandom where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2c: the payload of Parun.Types.Effect's ChoosePlayerAtRandom arm:
-- which players randomness picks among (CR 701.9b), and where the pick is
-- bound. The SCOPE separates Ruhan of the Fomori's "choose an opponent at
-- random" from Strax, Sontaran Nurse's "choose a player at random", which
-- includes the chooser. Resolved through
-- Parun.Engine.PlayerEffect.playersInScope, against CR 109.5's "you".
data ChoosePlayerAtRandom = MkChoosePlayerAtRandom
  { scope :: PlayerScope.PlayerScope,
    slot :: SlotName.SlotName,
    -- | Players left out of the pick, Parun.Types.ChoosePlayer's field over a
    -- reference -- Territorial Hellkite's "that this creature didn't attack
    -- during your last combat". One naming nobody excludes nobody.
    excluding :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
