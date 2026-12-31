{-# LANGUAGE Safe #-}

module Parun.Types.AttackedBy where

import qualified Parun.Types.SlotName as SlotName

-- | CR 508.1b / 608.2h: what a slot's creature is attacking, or was as it left.
data AttackedBy = MkAttackedBy
  { slot :: SlotName.SlotName,
    -- | Whether a battle counts ("the player or permanent") beside a player and a planeswalker.
    battles :: Bool
  }
  deriving (Eq, Ord, Show)
