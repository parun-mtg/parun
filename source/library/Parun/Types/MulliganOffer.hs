{-# LANGUAGE Safe #-}

module Parun.Types.MulliganOffer where

import qualified Numeric.Natural as Natural

-- | CR 103.5: what a player declaring whether to mulligan is told: how many
-- they have taken, and what another would cost, which differs where the first
-- is free (CR 103.5c).
data MulliganOffer = MkMulliganOffer
  { -- | The raw number of mulligans taken so far, any free one (CR 103.5c) included.
    taken :: Natural.Natural,
    -- | CR 103.5 / 103.5c: how many cards another mulligan would bottom, uncapped by hand size.
    bottomCount :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
