{-# LANGUAGE Safe #-}

module Parun.Types.TapForTotalPower where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TotalPowerAct as TotalPowerAct

-- | CR 702.122a: crew's cost, or the same choice spent by another act.
-- `totalPower` is a threshold, so the cost doesn't fix how many objects are
-- tapped.
data TapForTotalPower keyword = MkTapForTotalPower
  { totalPower :: Natural.Natural,
    whichPermanents :: Filter.Filter keyword,
    -- | The keyword whose cost this is, which Modification.TapsCounting names; Nothing outside one.
    keywordCost :: Maybe TapKeyword.TapKeyword,
    -- | Whether the permanents chosen are tapped or sacrificed.
    act :: TotalPowerAct.TotalPowerAct
  }
  deriving (Eq, Ord, Show)
