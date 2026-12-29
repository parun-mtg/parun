{-# LANGUAGE Safe #-}

module Parun.Types.BecameAttached where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Recipient as Recipient

-- | CR 701.3a: one Aura, Equipment or Fortification BECOMING ATTACHED to an
-- object or player, one that enters already attached included (CR 608.3c,
-- 303.4f).
--
-- A record rather than positional fields because swapping the ObjectId inside
-- `host` with `attachment` would still typecheck.
data BecameAttached = MkBecameAttached
  { -- | The permanent that became attached -- rule 701.3a's Aura, Equipment or
    -- Fortification. The live id, as of the attachment: for an entry this is the
    -- CR 400.7 incarnation on the battlefield rather than the id the spell had
    -- on the stack.
    attachment :: ObjectId.ObjectId,
    -- | What it became attached TO. A Recipient and not an ObjectId, because rule
    -- 701.3a says "to an object or player" and CR 702.5a lets an enchant ability
    -- name a player. Parun.Types.BecameTarget.targeted is the house style this
    -- follows.
    host :: Recipient.Recipient
  }
  deriving (Eq, Ord, Show)
