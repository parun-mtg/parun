{-# LANGUAGE Safe #-}

module Parun.Types.SetClassLevel where

import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.SlotName as SlotName

-- | CR 717.2a's first half: "[Cost]: This Class's level becomes N." A
-- designation (CR 717.2b), so this marks the slot's object rather than creating
-- a CR 613 modification.
--
-- BECOMES rather than increments; the "only if this Class is level N-1" half is
-- an ActivationRestriction.OnlyIf on the bar, not checked here.
data SetClassLevel = MkSetClassLevel
  { level :: ClassLevel.ClassLevel,
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
