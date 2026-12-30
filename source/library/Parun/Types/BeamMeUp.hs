{-# LANGUAGE Safe #-}

module Parun.Types.BeamMeUp where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's BeamMeUp arm: CR 702.196a's [cost],
-- plus the creatures this instance's return may not pick.
--
-- Parametric in the keyword because Keyword names this.
data BeamMeUp keyword = MkBeamMeUp
  { -- | CR 702.196a's "[cost]"; Parun.Engine.Cost.candidateCostsGiven adds the creature's return.
    cost :: Cost.Cost keyword,
    -- | CR 702.196b for this instance alone, its Filter.IsSource baked to the granter.
    --
    -- (data/scenarios/scotty-miracle-worker-can-be-returned-for-a-printed-beam-me-up.json)
    unreturnable :: Maybe (Filter.Filter keyword)
  }
  deriving (Eq, Ord, Show)
