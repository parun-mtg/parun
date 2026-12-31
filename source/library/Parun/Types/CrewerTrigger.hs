{-# LANGUAGE Safe #-}

module Parun.Types.CrewerTrigger where

import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.KeywordFamily as KeywordFamily

-- | CR 702.122b / 702.171c: which keyword's cost was paid, and which creature
-- was tapped for it, each such creature on its own.
data CrewerTrigger = MkCrewerTrigger
  { -- | Crew or saddle; no other family matches anything.
    keyword :: KeywordFamily.KeywordFamily,
    crewer :: ActingPermanent.ActingPermanent
  }
  deriving (Eq, Ord, Show)

-- | "When this creature crews" or "saddles". The codec's default crewer.
self :: KeywordFamily.KeywordFamily -> CrewerTrigger
self family = MkCrewerTrigger {keyword = family, crewer = ActingPermanent.Self}
