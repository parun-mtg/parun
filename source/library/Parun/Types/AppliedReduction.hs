{-# LANGUAGE Safe #-}

module Parun.Types.AppliedReduction where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter

-- | CR 601.2f: ONE cost reduction as it applies to one cost. Its restrictions
-- are per-EFFECT, so two reductions applying to one cost can disagree about
-- either, and Parun.Engine.CostAdjustments.applyAdjustments folds them one at a
-- time.
data AppliedReduction = MkAppliedReduction
  { -- | What comes off, as an amount of MANA rather than a number: CR 118.7
    -- reduces a cost by mana of a stated type, and Sapphire Medallion's {1} and
    -- Edgewalker's {W}{B} are the same shape of thing.
    amount :: ManaCost.ManaCost,
    -- | The fewest mana this effect may leave in the cost: Heartstone's "This
    -- effect can't reduce the mana in that cost to less than one mana" (CR
    -- 101.1). Zero is "no floor", since CR 601.2f already floors every total at
    -- {0}.
    --
    -- A floor never RAISES a cost that was already below it (Heartstone's
    -- ruling): the clamp is on what that reduction took, not on the cost.
    atLeast :: Natural.Natural,
    -- | The mana this effect confines itself to: Edgewalker's "This effect
    -- reduces only the amount of colored mana you pay" (CR 101.1). A colour
    -- word there is text CR 612.2 rewrites, where the amount's symbol is not.
    --
    -- Nothing leaves CR 118.7b-d in force: a coloured or colourless reduction
    -- the cost cannot use spills onto its generic component. A confinement
    -- stops that spill and drops a typed reducing symbol it does not admit.
    reducesOnly :: Maybe ManaFilter.ManaFilter
  }
  deriving (Eq, Ord, Show)
