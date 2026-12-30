{-# LANGUAGE Safe #-}

module Parun.Types.Echo where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.KeywordCount as KeywordCount

-- | The payload of Parun.Types.Keyword's Echo arm: CR 702.30a's [cost].
data Echo keyword = MkEcho
  { cost :: Cost.Cost keyword,
    -- | CR 107.3c: the text's X for an {X} in `cost`, read as the trigger resolves (CR 608.2h).
    --
    -- (data/scenarios/volcano-hellion-reads-its-echo-x-after-a-response-changes-its-controller-s-life.json)
    definedX :: Maybe (KeywordCount.KeywordCount keyword)
  }
  deriving (Eq, Ord, Show)
