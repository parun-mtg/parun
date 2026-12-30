{-# LANGUAGE Safe #-}

module Parun.Types.Tap where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Tap arm (CR 701.26a).
data Tap = MkTap
  { ref :: ObjectRef.ObjectRef,
    -- | Where the permanents this tapped are bound, as a group; nothing is bound if none were.
    tapped :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the player told to tap; Nothing for the resolving object's controller.
    tapper :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)

-- | Tap what the ObjectRef names, binding nothing, tapped by the controller.
plain :: ObjectRef.ObjectRef -> Tap
plain r = MkTap {ref = r, tapped = Nothing, tapper = Nothing}
