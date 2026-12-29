{-# LANGUAGE Safe #-}

module Parun.Types.CostReduction where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Quantity as Quantity

-- | CR 601.2f: a reduction a spell's own text applies to its own cost ("This
-- spell costs {3} less to cast for each other spell cast this turn"). Its
-- 'direction' makes it an increase instead.
--
-- Printed (CastingCosts.costReductions), granted
-- (Parun.Types.GrantedAbility.SelfCostReduction), or minted from a keyword by
-- Parun.Engine.Keyword.selfCostReductionsOf (CR 702.41a's affinity, CR
-- 702.125a's undaunted).
--
-- A permanent discounting other spells is Parun.Types.CostModifier's reduction
-- instead.
--
-- A printed one is read straight off the card, or its copy stamp
-- (Parun.Engine.Game.castingFaceOf), by Parun.Engine.Cost.selfReductions, which
-- drops it when a layer-6 wipe is in force on the object (CR 613.1f). A granted
-- one is read off the projection. CR 113.6d has it function on the stack.
data CostReduction = MkCostReduction
  { -- | What ONE of the things counted takes off -- Thrasta's {3}.
    --
    -- A ManaCost and not a number, for Parun.Types.AppliedReduction's reason: CR
    -- 118.7 reduces a cost by mana of a stated type, and
    -- Parun.Engine.CostAdjustments.applyAdjustments already reads a reduction's generic and
    -- typed halves apart -- Ertai's Scorn's {U} is a typed one.
    amount :: ManaCost.ManaCost,
    -- | CR 601.2f: what ONE of the things counted adds besides mana -- Phyrexian
    -- Purge's "3 life more ... for each target". A reduction carries none
    -- (Parun.Codec.CostReduction refuses one beside Less): it joins
    -- Parun.Types.CostAdjustments.components, paid like a printed additional
    -- cost.
    components :: [CostComponent.CostComponent Keyword.Keyword],
    -- | How many times 'amount' comes off, evaluated at CR 601.2f against the
    -- state as it stands there and never against an earlier snapshot. CR
    -- 601.2c's targets are announced by then, so it may count them: Fireball's
    -- "for each target beyond the first" is a BoundCount of its own slot less
    -- one.
    --
    -- Thrasta's "other" needs no exclusion: CR 601.2i makes a spell cast only
    -- after CR 601.2f, so the spell being totalled has filed no
    -- GameEvent.SpellCast for the count to pick up.
    perEach :: Quantity.Quantity,
    -- | CR 601.2f: when the reduction applies at all; Nothing is unconditional.
    condition :: Maybe Condition.Condition,
    -- | CR 601.2c / 601.2f: the reduction applies only if the spell targets
    -- something this matches, asked of each announced object target with the
    -- spell as the source (Bury in Books). Nothing names no target.
    --
    -- Apart from 'condition' because this is asked of each target alone: the
    -- gates that measure a cost before CR 601.2c
    -- (Parun.Engine.Cast.payableCostAt) can treat two targets this answers
    -- alike as interchangeable (Parun.Engine.Cost.aimingSignature).
    whichTargets :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 601.2c / 601.2f: whether 'whichTargets' asks that NO announced
    -- target match it rather than one -- Mavinda, Students\' Advocate\'s "if
    -- that spell doesn\'t target a creature you control", which a spell with no
    -- target at all satisfies.
    noneTargeted :: Bool,
    -- | Whether 'amount' comes off the total or goes onto it -- Dragon's Prey's
    -- "costs {2} more", which joins Parun.Types.CostAdjustments.increases whole
    -- -- or is what each previous cast adds in place of CR 903.8's {2}, as
    -- Liesa, Shroud of Dusk's 2 life is (Parun.Engine.Cost.commanderTax).
    direction :: CostDirection.CostDirection
  }
  deriving (Eq, Ord, Show)
