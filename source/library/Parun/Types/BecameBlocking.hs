{-# LANGUAGE Safe #-}

module Parun.Types.BecameBlocking where

import qualified Data.Set as Set
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot

-- | CR 509.1g: a creature became a blocking creature, and which attacking
-- creature it is blocking.

-- BOTH ids are an ObjectId and they are NOT interchangeable, so they are named
-- rather than positional: a swap would say the attacker blocked the blocker.
data BecameBlocking = MkBecameBlocking
  { blocker :: ObjectId.ObjectId,
    attacker :: ObjectId.ObjectId,
    -- | Which road made this creature a blocking creature. Three of this
    -- event's readers split on it: CR 509.3b's "whenever [a creature] blocks a
    -- creature" won't trigger for CR 509.4's road and will for the other two,
    -- CR 509.3d's "becomes blocked by a creature" triggers for all three, and
    -- CR 509.3e's attacker-side forms read the declared road off
    -- GameEvent.AttackerBlocked instead and so refuse it here.
    producer :: BlockProducer.BlockProducer,
    -- | CR 509.1h: whether the ATTACKER was already a blocked creature
    -- immediately before this event, read before the write that made it.
    --
    -- Not derivable from Combat.blockers when a trigger condition is scanned:
    -- the write has already put this blocker into the attacker's entry, and a
    -- surviving key can hold an EMPTY set, a creature remaining blocked once
    -- its blockers are gone.
    --
    -- Rule 509.3e's attacker-side form reads it (Parun.Types.BlockCount.AtLeast
    -- under Parun.Types.BlockRole.Attacker), firing off an arrival only when no
    -- GameEvent.AttackerBlocked rode the same arrival, so that one
    -- becoming-blocked is not answered twice (CR 509.3c).
    attackerWasBlocked :: Bool,
    -- | CR 509.3e's comparand: the creatures blocking the ATTACKER immediately
    -- before this event, read before the write that added this blocker.
    --
    -- Exactly one creature joins per event by CR 509.4, so a count trigger's
    -- floor is crossed here when this many plus one equals it. The effect road
    -- (BlockProducer.ByEffect) and CR 509.1's declaration are one simultaneous
    -- change, so every pair carries the same set here.
    --
    -- Not derivable from Combat.blockers when the condition is scanned: several
    -- creatures can be put onto the battlefield blocking one attacker BEFORE
    -- any of them is scanned (CR 603.3, CR 614.16), so that entry holds the
    -- whole batch.
    --
    -- The SET rather than a count, since a filtered trigger counts only the ids
    -- its Filter admits, through CR 608.2h last known information.
    blockersBefore :: Set.Set ObjectId.ObjectId,
    -- | CR 509.3f / 608.2i: the blocker and the attacker as they stood when
    -- this event was recorded, which Filter.DeclaredThisTurn's partner is
    -- asked of later in the turn (Parun.Engine.Count.blocksThisTurn).
    blockerSnapshot :: ObjectSnapshot.ObjectSnapshot,
    attackerSnapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
