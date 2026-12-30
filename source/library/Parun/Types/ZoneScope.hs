{-# LANGUAGE Safe #-}

module Parun.Types.ZoneScope where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 400.1: whose library, hand or graveyard, for the zones each player has
-- their own of. No arm names a zone.
data ZoneScope
  = -- | CR 109.5: a scope resolved against the reading caller's perspective.
    Scoped PlayerScope.PlayerScope
  | -- | CR 601.2c / CR 608.2b: the players another target slot names; as a pool, any it yet may.
    --
    -- A repeated mode's later occurrences rename the slot alongside the slot
    -- keys (CR 700.2d).
    InSlot SlotName.SlotName
  | -- | CR 108.4 / CR 608.2h: the controller of the object a slot names, by last known information.
    --
    -- With Just a second slot, as the object last became blocked this turn by
    -- what that slot names (CR 509.1h, 509.3d).
    ControllerOfBound SlotName.SlotName (Maybe SlotName.SlotName)
  | -- | CR 601.2c: InSlot with its player resolved, a "for each opponent" copy's; runtime-only.
    BoundPlayer PlayerId.PlayerId
  deriving (Eq, Ord, Show)
