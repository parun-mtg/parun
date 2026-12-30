{-# LANGUAGE Safe #-}

module Parun.Types.Splice where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter

-- | CR 702.47a: "Splice onto [quality] [cost]".
data Splice keyword = MkSplice
  { -- | The [quality], matched against the spell being cast.
    onto :: Filter.Filter keyword,
    -- | The [cost], paid as an additional cost (CR 601.2f-h).
    cost :: Cost.Cost keyword
  }
  deriving (Eq, Ord, Show)
