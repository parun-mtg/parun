{-# LANGUAGE Safe #-}

module Parun.Types.QualitiesHeld where

import qualified Parun.Types.HeldShare as HeldShare
import qualified Parun.Types.SlotName as SlotName

-- | CR 105.2 / 205.3m: the qualities a choice is confined to, by the objects a slot holds.
data QualitiesHeld = MkQualitiesHeld
  { slot :: SlotName.SlotName,
    share :: HeldShare.HeldShare
  }
  deriving (Eq, Ord, Show)
