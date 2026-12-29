{-# LANGUAGE Safe #-}

module Parun.Types.BecameUnattached where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Recipient as Recipient

-- | CR 701.3d: one Aura, Equipment or Fortification CEASING to be attached to
-- the object or player it was attached to, by whatever route. Recorded by
-- Parun.Engine.Event.Caused.unattach, or, for an attachment leaving the game
-- (CR 800.4a, 730.4a), off Parun.Engine.Event.Leave.leavingUnattachment.
--
-- Not recorded by Parun.Engine.Phasing (CR 702.26j): becoming unattached does
-- not trigger on phasing. Parun.PhasingSpec holds that fence.
data BecameUnattached = MkBecameUnattached
  { -- | The permanent that became unattached -- rule 701.3d's Aura, Equipment or
    -- Fortification. The id it had while it was attached, which is the key its
    -- CR 608.2h last known information is filed under when the route was the
    -- attachment leaving the battlefield.
    attachment :: ObjectId.ObjectId,
    -- | What it became unattached FROM. A Recipient for BecameAttached's reason:
    -- rule 701.3d says "from that object or player", and CR 702.5a's enchant
    -- ability can name a player.
    host :: Recipient.Recipient
  }
  deriving (Eq, Ord, Show)
