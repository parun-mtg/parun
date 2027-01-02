{-# LANGUAGE Safe #-}

module Parun.Types.MoveCounters where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 122.5: move counters from the first side to the second, either of which
-- may be a group, every pair then its own move. How many land on each of a
-- second group is the player's answer (Parun.Types.Prompt's
-- ChooseDistributedMovedCounters).
--
-- Unprinted: a group destination under MovedKinds.EachAbsentKind, which moves
-- nothing. Parun.EffectLintSpec's "no card moves counters onto a group under a
-- kinds arm the distribution cannot ask" keeps it out of card data.
--
-- One batch per kind crosses: one removal of it per first object, and one
-- placement of it per destination (CR 608.2f), so that CR 614.16 and CR 122.7
-- see one apiece.
data MoveCounters = MkMoveCounters
  { from :: ObjectRef.ObjectRef,
    kinds :: MovedKinds.MovedKinds,
    -- | The slot for how many counters moved in all (CR 122.5), 0 included; Nothing if unread.
    slot :: Maybe SlotName.SlotName,
    -- | CR 122.5: each counter lands as a kind its new holder refers to, else this; Nothing as it was.
    --
    -- Unprinted: a group destination of a move that changes kinds, which moves
    -- nothing. Parun.EffectLintSpec's "no card moves counters onto a group
    -- under a kinds arm the distribution cannot ask" keeps it out of card data.
    becoming :: Maybe (CounterKind.CounterKind Keyword.Keyword),
    to :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
