{-# LANGUAGE Safe #-}

module Parun.Types.Protection where

import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's Protection arm (CR 702.16a).
data Protection keyword = MkProtection
  { -- | CR 702.16a's "[quality]", which every protection ability states.
    quality :: Filter.Filter keyword,
    -- | CR 702.16n: attached permanents this instance leaves on; new ones still can't attach.
    spares :: Maybe (Filter.Filter keyword)
  }
  deriving (Eq, Ord, Show)
