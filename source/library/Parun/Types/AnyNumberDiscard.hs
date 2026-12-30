{-# LANGUAGE Safe #-}

module Parun.Types.AnyNumberDiscard where

import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.9b / 107.1c's discard: EVERY player the reference names discards any
-- number of the cards in their own hand the Filter matches, up to its ceiling
-- where it has one, each choosing their own.
data AnyNumberDiscard = MkAnyNumberDiscard
  { player :: PlayerRef.PlayerRef,
    cards :: AnyNumberMatching.AnyNumberMatching,
    -- | Where the discarded cards are bound, the UNION across every discarder.
    --
    -- A per-player "that many" narrows it by Filter.HeldByRecipient Owner.
    discarded :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
