{-# LANGUAGE Safe #-}

module Parun.Types.TapPermanents where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Trait as Trait

-- | CR 601.2f: tap, or untap, exactly this many permanents the payer chooses
-- out of the ones the Filter admits, as a cost. "Tap any number" is an
-- announced count (CR 601.2b).
data TapPermanents keyword = MkTapPermanents
  { count :: CostAmount.CostAmount,
    whichPermanents :: Filter.Filter keyword,
    -- | What the permanents chosen must hold in common, if anything (CR 205.3m), judged jointly.
    sharing :: Maybe Trait.Trait,
    -- | The state each is put in: Tapped taps it (CR 701.26a), Untapped untaps it (CR 701.26b).
    becoming :: TapState.TapState
  }
  deriving (Eq, Ord, Show)
