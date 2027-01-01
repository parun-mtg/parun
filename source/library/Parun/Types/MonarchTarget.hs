{-# LANGUAGE Safe #-}

module Parun.Types.MonarchTarget where

import qualified Parun.Types.SlotName as SlotName

-- | CR 726.1: the one player who becomes the monarch (CR 726.3), or that none is.
data MonarchTarget
  = -- | The resolving controller.
    TheController
  | -- | CR 726.2: the controller of the ability's source object, the damaging creature.
    ControllerOfSource
  | -- | The player bound in a target slot (CR 601.2c).
    InSlot SlotName.SlotName
  | -- | Nobody, as where CR 726.4 finds no heir (Fioran Reformist).
    Nobody
  deriving (Eq, Ord, Show)
