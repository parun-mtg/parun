{-# LANGUAGE Safe #-}

module Parun.Types.AttackerBlocked where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 509.1h: an attacking creature became blocked, and the player it is
-- attacking. The defending player is CARRIED rather than derived because
-- Parun.Engine.Event.Binding.eventBindings takes no game state (CR 508.5).
data AttackerBlocked = MkAttackerBlocked
  { attacker :: ObjectId.ObjectId,
    defender :: PlayerId.PlayerId,
    -- | CR 509.3e's comparand: the creatures blocking the attacker as it became
    -- a blocked creature (CR 509.1h); exactly the arrival on CR 509.3c's road,
    -- and none where an effect makes a creature blocked by nothing.
    --
    -- Carried rather than read off Combat.blockers when the condition is
    -- scanned, where later arrivals are already in the entry (CR 603.3). The
    -- set rather than a count because a filtered CR 509.3e trigger asks about
    -- each blocker.
    blockers :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
