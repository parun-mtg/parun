{-# LANGUAGE Safe #-}

module Parun.Types.PickedAct where

import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d: what a later instruction does with a permanent
-- Parun.Types.ChoosePermanents picks, so one it can't be done to is not offered.
data PickedAct
  = -- | The act is performed on the pick.
    Caused CausedAct.CausedAct
  | -- | CR 701.3a: the pick is attached to what the slot names (Unexpected Request).
    AttachTo SlotName.SlotName
  | -- | CR 701.3a: the source is attached to the pick (Kudzu).
    AttachSource
  deriving (Eq, Ord, Show)
