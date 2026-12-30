{-# LANGUAGE Safe #-}

module Parun.Types.ControlPlayer where

import qualified Parun.Types.SlotName as SlotName

-- | CR 724.2: which slot names the player controlled for this resolution, and
-- CR 724.7's restriction that rides with the control.
data ControlPlayer = MkControlPlayer
  { slot :: SlotName.SlotName,
    -- | Word of Command's mana clause; see Parun.Types.PlayerControl.
    manaFromLandsOnly :: Bool
  }
  deriving (Eq, Ord, Show)
