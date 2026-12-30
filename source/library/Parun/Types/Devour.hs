{-# LANGUAGE Safe #-}

module Parun.Types.Devour where

import qualified Parun.Types.DevourCount as DevourCount
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's Devour arm: CR 702.82a's "devour N"
-- and CR 702.82c's "devour [quality] N".
data Devour keyword = MkDevour
  { -- | CR 702.82c's [quality]; Nothing is CR 702.82a's bare "creatures".
    quality :: Maybe (Filter.Filter keyword),
    count :: DevourCount.DevourCount
  }
  deriving (Eq, Ord, Show)
