{-# LANGUAGE Safe #-}

module Parun.Types.Echo where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.KeywordCount as KeywordCount

-- | The payload of Parun.Types.Keyword's Echo arm: CR 702.30a's [cost].
--
-- PARAMETRIC in the keyword for Parun.Types.Cycling's reason: Cost and
-- KeywordCount can name a Keyword, and Keyword names this. Only
-- @Echo Keyword.Keyword@ is ever written.
data Echo keyword = MkEcho
  { cost :: Cost.Cost keyword,
    -- | CR 107.3c's X the text defines for an {X} in `cost`, read as the echo
    -- trigger resolves (CR 608.2h), Parun.Types.PayGate's x: Volcano
    -- Hellion's "where X is your life total". Nothing is a printed cost.
    -- data/scenarios/volcano-hellion-pays-an-echo-cost-of-its-controller-s-life-total-as-the-echo-resolves.json
    -- proves the resolution-time read.
    definedX :: Maybe (KeywordCount.KeywordCount keyword)
  }
  deriving (Eq, Ord, Show)
