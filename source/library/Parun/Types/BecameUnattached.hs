{-# LANGUAGE Safe #-}

module Parun.Types.BecameUnattached where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Recipient as Recipient

-- | CR 701.3d: one Aura, Equipment or Fortification CEASING to be attached to
-- the object or player it was attached to, by whatever route, leaving the game
-- included (CR 800.4a, 730.4a).
--
-- Not recorded by Parun.Engine.Phasing: becoming unattached does not trigger on
-- phasing (CR 702.26j) (Parun.PhasingSpec).
data BecameUnattached = MkBecameUnattached
  { -- | What became unattached, by the id it had while attached, which keys its CR 608.2h record.
    attachment :: ObjectId.ObjectId,
    -- | What it became unattached from, an object or a player (CR 702.5a).
    host :: Recipient.Recipient
  }
  deriving (Eq, Ord, Show)
