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
    -- | CR 509.3e's comparand: the creatures blocking it as it became blocked (CR 509.1h).
    --
    -- Not Combat.blockers when the condition is scanned, where later arrivals
    -- are already in the entry (CR 603.3).
    blockers :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
