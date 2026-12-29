{-# LANGUAGE Safe #-}

module Parun.Types.TapPermanents where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's TapPermanents arm: CR 601.2f's
-- "tapping permanents" as a cost, spent by tapping (or untapping) exactly this
-- many permanents the payer chooses out of the ones the Filter admits
-- (Springleaf Drum), Explosive Singularity's "tap any number" being the
-- announced count (CR 601.2b).
--
-- Not shared with Parun.Types.TapForTotalPower, whose totalPower is a THRESHOLD
-- on an aggregate and determines no count.
data TapPermanents keyword = MkTapPermanents
  { count :: CostAmount.CostAmount,
    whichPermanents :: Filter.Filter keyword,
    -- | What the permanents tapped must hold in common, if anything -- Weight
    -- of Conscience's "two untapped creatures you control that share a
    -- creature type" (CR 205.3m). A joint condition on the chosen set, which no
    -- per-candidate Filter can state.
    sharing :: Maybe Trait.Trait,
    -- | The state each chosen permanent is put in: Tapped taps it (CR
    -- 701.26a), Untapped untaps it (CR 701.26b) -- Benthic Explorers' "Untap
    -- a tapped land an opponent controls".
    becoming :: TapState.TapState
  }
  deriving (Eq, Ord, Show)
