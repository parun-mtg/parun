{-# LANGUAGE Safe #-}

module Parun.Types.CrewerTrigger where

import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TapKeyword as TapKeyword

-- | CR 702.122b / 702.171c / 702.184a: which keyword's cost was paid, which
-- creature was tapped for it, each such creature on its own, and what it
-- crewed, saddled or stationed.
data CrewerTrigger = MkCrewerTrigger
  { keyword :: TapKeyword.TapKeyword,
    crewer :: ActingPermanent.ActingPermanent,
    crewed :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)

-- | A creature that crews, saddles or stations anything.
by :: TapKeyword.TapKeyword -> ActingPermanent.ActingPermanent -> CrewerTrigger
by k c = MkCrewerTrigger {keyword = k, crewer = c, crewed = Filter.And []}

-- | "When this creature crews" or "saddles". The codec's defaults.
self :: TapKeyword.TapKeyword -> CrewerTrigger
self k = by k ActingPermanent.Self
