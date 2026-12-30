{-# LANGUAGE Safe #-}

module Parun.Types.BecameBlocking where

import qualified Data.Set as Set
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot

-- | CR 509.1g: a creature became a blocking creature, and which attacking
-- creature it is blocking.
data BecameBlocking = MkBecameBlocking
  { blocker :: ObjectId.ObjectId,
    attacker :: ObjectId.ObjectId,
    -- | Which road made this a blocking creature: CR 509.3b, CR 509.3d and CR 509.3e differ on it.
    producer :: BlockProducer.BlockProducer,
    -- | CR 509.1h: whether the ATTACKER was already blocked before this event's write.
    --
    -- Not derivable from Combat.blockers when a trigger condition is scanned:
    -- this blocker is already in the entry, and a surviving key can hold an
    -- EMPTY set.
    attackerWasBlocked :: Bool,
    -- | CR 509.3e's comparand: the creatures blocking the ATTACKER before this event's write.
    --
    -- Exactly one creature joins per event by CR 509.4, so a count trigger's
    -- floor is crossed here when this many plus one equals it.
    -- BlockProducer.ByEffect and CR 509.1's declaration are one simultaneous
    -- change, so every pair carries the same set.
    --
    -- Not derivable from Combat.blockers when the condition is scanned, which
    -- can hold a whole later batch (CR 603.3, CR 614.16). A SET, since a
    -- filtered trigger counts only the ids its Filter admits.
    blockersBefore :: Set.Set ObjectId.ObjectId,
    -- | CR 509.3f / 608.2i: the blocker, then the attacker, as they stood when this was recorded.
    blockerSnapshot :: ObjectSnapshot.ObjectSnapshot,
    attackerSnapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
