{-# LANGUAGE Safe #-}

module Parun.Types.ZoneScope where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 400.1's WHOSE, for the zones that rule gives each player their own of:
-- which graveyards Parun.Types.Pool.CardsInGraveyard draws from and
-- Parun.Types.ObjectRef.EachCardInGraveyard sweeps, which hands and libraries
-- Parun.Types.ObjectRef.EachCardInHiddenZone sweeps, and which graveyards
-- Parun.Types.ObjectRef.ChosenCardInGraveyard offers candidates out of. No arm
-- names a zone.
--
-- Not Parun.Types.PlayerScope, two of whose readers have no slots to resolve an
-- InSlot arm with, nor Parun.Types.PlayerRef, whose Relative arm cannot say
-- "each opponent" (CR 102.3) as one value. All readers resolve it through
-- Parun.Engine.Target.zoneScopePlayers.
data ZoneScope
  = -- | CR 109.5, resolved against the reading caller's perspective -- Raise
    -- Dead's "your graveyard", Withered Wretch's "a graveyard".
    Scoped PlayerScope.PlayerScope
  | -- | The graveyards of the players another target slot names -- Dwell on the
    -- Past's "their graveyard". CR 601.2c's announcement states no order among
    -- targets, so as a target pool is read the slot holds the players it could
    -- still be answered with; at CR 608.2b's re-check, the one it was.
    --
    -- The PRINTED slot name, which a REPEATED mode's later occurrences rename
    -- alongside the slot keys (Parun.Engine.Modal.instanceTargetSlots, CR
    -- 700.2d).
    InSlot SlotName.SlotName
  | -- | CR 108.4 / CR 608.2h: the controller of the OBJECT a slot names (Hour
    -- of Glory's "its controller reveals their hand"), through last known
    -- information, since the clause naming the player generally moved the
    -- object first.
    --
    -- With Just a second slot, the controller as the object last became blocked
    -- this turn by the object that slot names (CR 509.1h, 509.3d; Glyph of
    -- Reincarnation).
    ControllerOfBound SlotName.SlotName (Maybe SlotName.SlotName)
  | -- | CR 601.2c: InSlot with its player resolved -- one copy of a "for each
    -- opponent" slot's "that player's graveyard" (Parun.Engine.Target.announcedSlots).
    -- Runtime-only, Parun.Types.Filter.HeldByPlayer's posture.
    BoundPlayer PlayerId.PlayerId
  deriving (Eq, Ord, Show)
