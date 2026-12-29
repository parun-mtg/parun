{-# LANGUAGE Safe #-}

module Parun.Types.ControlPlayer where

import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's ControlPlayerThisResolution arm (CR
-- 724.2): which slot names the player controlled, and CR 724.7's restriction
-- that rides with the control. No duration field, the arm being its duration:
-- CR 724.1's control is SCHEDULED for a later turn, so ControlPlayerNext writes
-- a different field of the game state.
data ControlPlayer = MkControlPlayer
  { slot :: SlotName.SlotName,
    -- | Word of Command's mana clause; see Parun.Types.PlayerControl.
    manaFromLandsOnly :: Bool
  }
  deriving (Eq, Ord, Show)
