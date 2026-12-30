{-# LANGUAGE Safe #-}

module Parun.Types.BecameAttached where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Recipient as Recipient

-- | CR 701.3a: one Aura, Equipment or Fortification BECOMING ATTACHED to an
-- object or player, one that enters already attached included (CR 608.3c,
-- 303.4f).
data BecameAttached = MkBecameAttached
  { -- | What became attached, by its live id: on entry, the battlefield's (CR 400.7).
    attachment :: ObjectId.ObjectId,
    -- | What it became attached to, an object or a player (CR 702.5a).
    host :: Recipient.Recipient
  }
  deriving (Eq, Ord, Show)
