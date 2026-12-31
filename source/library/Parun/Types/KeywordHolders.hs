{-# LANGUAGE Safe #-}

module Parun.Types.KeywordHolders where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Zone as Zone

-- | CR 702.1c: the objects whose keywords a "the same is true for" grant reads
-- (Parun.Types.Modification's GainKeywordsAmong).
data KeywordHolders
  = -- | CR 400.1: the objects in this zone now (Concerted Effort).
    InZone Zone.Zone
  | -- | CR 607.2q / 608.2i: every card the source's own abilities ever exiled, as last there.
    EverExiledWithSource
  | -- | CR 608.2h: the objects the resolution's slots name, each as it is or last was (Mutable Pupa).
    --
    -- Unprinted: a static grant of these, which names no resolution's slots;
    -- Parun.AbilitySlotLintSpec's "CR 608.2h no card writes a static lend of
    -- bound objects" keeps it out of card data.
    Bound
  | -- | CR 905.2b: the creature cards of this name the source's controller removed from the draft.
    --
    -- By the keywords noted of them: no object, so the grant's Filter is asked
    -- of none.
    RemovedFromDraft CardName.CardName
  deriving (Eq, Ord, Show)
