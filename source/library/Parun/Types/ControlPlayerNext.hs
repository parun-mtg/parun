{-# LANGUAGE Safe #-}

module Parun.Types.ControlPlayerNext where

import qualified Parun.Types.ControlSpan as ControlSpan
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's ControlPlayerNext arm (CR 724.1): which
-- slot names the player controlled, which stretch of their time it waits for,
-- and who controls them.
data ControlPlayerNext = MkControlPlayerNext
  { slot :: SlotName.SlotName,
    during :: ControlSpan.ControlSpan,
    -- | The controlling player, who must be exactly one player: the effect's
    -- controller for Mindslaver, the other target for Cruel Entertainment.
    decider :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
