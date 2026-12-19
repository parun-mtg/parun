{-# LANGUAGE Safe #-}

module Parun.Types.TapForTotalPower where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TotalPowerAct as TotalPowerAct

-- | The payload of Parun.Types.CostComponent's TapForTotalPower arm (#1305): CR
-- 702.122a's crew cost, or the same choice spent by another act (`act`).
--
-- PARAMETRIC in the keyword for the Filter it carries, exactly as
-- Parun.Types.CostComponent is.
--
-- totalPower is a THRESHOLD and not a count, which is CR 702.122a's "or
-- greater": how many objects are tapped is not determined by the cost at all.
-- That is why this is not Parun.Types.Sacrifice under another name -- see that
-- module.
data TapForTotalPower keyword = MkTapForTotalPower
  { totalPower :: Natural.Natural,
    whichPermanents :: Filter.Filter keyword,
    -- | The rule-702 keyword whose cost this is (crew, saddle; station taps one
    -- creature, CR 702.184a, so never this cost), which
    -- Modification.TapsCounting names; Nothing when printed
    -- outside one (data/cards/synthetic-crewed-battery.json).
    keywordCost :: Maybe TapKeyword.TapKeyword,
    -- | What the payment does to the permanents chosen: taps them, the
    -- constructor's name, or sacrifices them (Phyrexian Dreadnought).
    act :: TotalPowerAct.TotalPowerAct
  }
  deriving (Eq, Ord, Show)
