{-# LANGUAGE Safe #-}

module Parun.Types.SetClassLevel where

import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.SlotName as SlotName

-- | CR 717.2a: the slot's object becomes this level, a designation (CR 717.2b).
--
-- The "only if this Class is level N-1" half is an ActivationRestriction.OnlyIf
-- on the bar, not checked here.
data SetClassLevel = MkSetClassLevel
  { level :: ClassLevel.ClassLevel,
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
