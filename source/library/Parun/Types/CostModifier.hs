{-# LANGUAGE Safe #-}

module Parun.Types.CostModifier where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PerTarget as PerTarget
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TurnOrdinal as TurnOrdinal

-- | CR 601.2f's increase, reduction, additional cost or floor, applied by a
-- CR 613.11 effect to the spells or activations (CR 602.2b) its subject names.
data CostModifier = MkCostModifier
  { -- | Spells, or activated abilities and what narrows them.
    subject :: CostSubject.CostSubject,
    -- | The spell, or the activated ability's SOURCE object, matched against its projection.
    matching :: Filter.Filter Keyword.Keyword,
    -- | CR 601.2c: applies only if `leastTargets` announced targets match, once however many do.
    whichTargets :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 601.2c: the least number of DISTINCT announced targets `whichTargets` must match.
    leastTargets :: Natural.Natural,
    -- | CR 601.2c: applies once per DISTINCT announced target matched, or `each` times for it.
    perTarget :: Maybe PerTarget.PerTarget,
    -- | CR 601.2f: the change applies this many times, multiplied by `perTarget`'s count if given.
    --
    -- A resolving effect storing the change fixes it then (CR 608.2h;
    -- data/scenarios/mutated-cultist/the-next-spell-costs-1-less-for-each-counter-removed-from-a-permanent.json).
    perEach :: Maybe Quantity.Quantity,
    -- | What `perEach` is counted against, and whose "you" it reads.
    countedAgainst :: CountedAgainst.CountedAgainst,
    -- | Only the nth matching activation or cast the player begins in a turn the scope admits.
    --
    -- Counted whether or not an earlier one was changed or this effect existed
    -- yet (Uthros Psionicist's ruling).
    onlyNth :: Maybe TurnOrdinal.TurnOrdinal,
    -- | What it does to the total cost.
    change :: CostChange.CostChange
  }
  deriving (Eq, Ord, Show)
