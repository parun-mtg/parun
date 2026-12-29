{-# LANGUAGE Safe #-}

module Parun.Types.MoveCounters where

import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's MoveCounters arm (CR 122.5).
--
-- An ObjectRef on each side, either of which may name a group, every pair then
-- being its own move. A group on the first side gathers counters in (Spike
-- Cannibal); one on the second spreads them out (Forgotten Ancient), where how
-- many land on each is the player's answer (Parun.Types.Prompt's
-- ChooseDistributedMovedCounters).
--
-- Unprinted: a group destination under MovedKinds.EachAbsentKind, which moves
-- nothing. Parun.EffectLintSpec's "no card moves counters onto a group under a
-- kinds arm the distribution cannot ask" keeps it out of card data.
--
-- One batch per kind is what crosses: one removal of it per first object, and
-- one placement of it per destination (CR 608.2f), so CR 614.16 and CR 122.7
-- see one apiece. A count larger than the object has moves only as much as
-- possible (CR 609.3).
data MoveCounters = MkMoveCounters
  { from :: ObjectRef.ObjectRef,
    kinds :: MovedKinds.MovedKinds,
    -- | How many counters CR 122.5 actually moved, summed over every kind,
    -- first object and destination, for a later effect of the same resolution
    -- to read as Quantity.InSlot (Black Panther, Wakandan King). Bound even
    -- when nothing moved: an unbound slot would leave the rider's gate
    -- unevaluable. Nothing for a move nothing looks back at.
    slot :: Maybe SlotName.SlotName,
    to :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
