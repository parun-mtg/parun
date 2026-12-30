{-# LANGUAGE Safe #-}

module Parun.Types.CostReduction where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Quantity as Quantity

-- | CR 601.2f: a reduction a spell's own text applies to its own cost, or an
-- increase as `direction` says. Printed, granted, or minted from a keyword
-- (Parun.Engine.Keyword.selfCostReductionsOf). A permanent discounting other
-- spells is Parun.Types.CostModifier's instead.
--
-- It functions on the stack (CR 113.6d). A printed one is read straight off the
-- card or its copy stamp, so Parun.Engine.Cost.selfReductions must drop it when
-- a layer-6 wipe is in force on the object (CR 613.1f).
data CostReduction = MkCostReduction
  { -- | What ONE of the things counted takes off, by type of mana (CR 118.7).
    amount :: ManaCost.ManaCost,
    -- | CR 601.2f: what ONE of the things counted adds besides mana; none beside Less.
    components :: [CostComponent.CostComponent Keyword.Keyword],
    -- | How many times `amount` comes off, read at CR 601.2f, the targets announced (CR 601.2c).
    --
    -- "Other" spells need no exclusion: the spell being totalled has filed no
    -- GameEvent.SpellCast yet (CR 601.2i).
    perEach :: Quantity.Quantity,
    -- | CR 601.2f: when the reduction applies at all; Nothing is unconditional.
    condition :: Maybe Condition.Condition,
    -- | CR 601.2c / 601.2f: applies only if the spell targets something this matches.
    --
    -- Apart from `condition` because this is asked of each target alone: gates
    -- before CR 601.2c can treat two targets it answers alike as
    -- interchangeable (Parun.Engine.Cost.aimingSignature).
    whichTargets :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 601.2c / 601.2f: whether `whichTargets` asks that NO target match; with none, it holds.
    noneTargeted :: Bool,
    -- | Whether `amount` comes off the total, goes onto it, or stands in for CR 903.8's {2}.
    direction :: CostDirection.CostDirection
  }
  deriving (Eq, Ord, Show)
