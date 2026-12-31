{-# LANGUAGE Safe #-}

module Parun.Types.PaidCopies where

import qualified Parun.Types.Cost as Cost

-- | CR 702.157a / 702.175a: a cost paid as a spell is cast for token copies of the permanent.
data PaidCopies keyword = MkPaidCopies
  { cost :: Cost.Cost keyword,
    -- | CR 707.9b: whether the tokens created this way aren't legendary (Proud Parent).
    nonlegendary :: Bool
  }
  deriving (Eq, Ord, Show)
