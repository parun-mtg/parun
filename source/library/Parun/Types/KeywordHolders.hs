{-# LANGUAGE Safe #-}

module Parun.Types.KeywordHolders where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Zone as Zone

-- | CR 702.1c: the objects whose keywords a "the same is true for" grant reads
-- (Parun.Types.Modification's GainKeywordsAmong).
data KeywordHolders
  = -- | CR 400.1: the objects in this zone now (Concerted Effort).
    InZone Zone.Zone
  | -- | CR 607.2q / 608.2i: every card the source's own abilities have exiled,
    -- one that has left exile as it last existed there (Soulflayer).
    EverExiledWithSource
  | -- | CR 905.2b: the creature cards the source's controller removed from the
    -- draft with cards of this name (Animus of Predation), by the keywords
    -- noted of them. No object, so the grant's Filter is asked of none.
    RemovedFromDraft CardName.CardName
  deriving (Eq, Ord, Show)
