{-# LANGUAGE Safe #-}

module Parun.Types.AppliedReduction where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter

-- | CR 601.2f: ONE cost reduction as it applies to one cost. Its restrictions
-- are per-EFFECT, so two reductions applying to one cost can disagree about
-- either.
data AppliedReduction = MkAppliedReduction
  { -- | CR 118.7: what comes off, as an amount of MANA rather than a number.
    amount :: ManaCost.ManaCost,
    -- | The fewest mana this effect may leave in the cost (CR 101.1); zero is no floor (CR 601.2f).
    --
    -- It limits what the reduction takes, and never RAISES a cost already below
    -- it (Heartstone's ruling, 2004-10-04).
    atLeast :: Natural.Natural,
    -- | CR 101.1: the mana this effect confines itself to; Nothing leaves CR 118.7b-d in force.
    --
    -- A confinement stops a typed reduction's spill onto the generic component,
    -- and drops a typed reducing symbol it does not admit.
    reducesOnly :: Maybe ManaFilter.ManaFilter,
    -- | CR 118.7e / 601.2f: amounts the payer may have come off in `amount`'s place ("{W} or {U} less").
    orElse :: [ManaCost.ManaCost]
  }
  deriving (Eq, Ord, Show)
