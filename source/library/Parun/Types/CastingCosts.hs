{-# LANGUAGE Safe #-}

module Parun.Types.CastingCosts where

import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.OptionalCost as OptionalCost

-- | CR 118.8 / 118.9 / 601.2f: what a face's rules text says about the cost to
-- cast it, held by Parun.Types.Face and, copiable with that text (CR 707.2),
-- by Parun.Types.ProjectedCharacteristics. Read off the card, or the copy
-- stamp's values where it carries one (Game.castingFaceOf), as the spell states
-- it on the stack (Parun.Engine.Projection.View.faceAsCast).
data CastingCosts = MkCastingCosts
  { -- | CR 118.8: this face's printed additional costs (Village Rites), which
    -- leave its mana cost alone (CR 118.8d).
    --
    -- MANDATORY, every one of them: an additional cost whose payment offers the
    -- caster a choice, or one that pays mana, rides 'additionalCostChoices'
    -- below, and an optional one paid a counted number of times
    -- 'optionalCosts'.
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 118.8 / 601.2b: this face's printed additional costs whose payment
    -- offers the caster a CHOICE (Caustic Exhale's "behold a Dragon or pay
    -- {1}").
    --
    -- A mandatory additional cost paying MANA is a choice of one option here
    -- (Water Whip's "waterbend {5}", CR 701.67b): a CostComponent is the
    -- non-mana half of a cost alone.
    --
    -- Every option applies on top of whichever candidate cost the caster
    -- announced (CR 118.9d).
    additionalCostChoices :: [CostChoice.CostChoice],
    -- | CR 118.8b / 601.2b: this face's printed optional additional costs
    -- announced as a count -- Taste of Paradise's "you may pay {1}{G} any
    -- number of times", Undergrowth's "you may pay {2}{R}". Parun.Engine.Cast
    -- binds each count under Binding.optionalCostPaid, which "for each
    -- additional {1}{G} you paid" and "if this spell's additional cost was
    -- paid" read; no keyword offers them, so they never make a spell kicked
    -- (CR 702.33d).
    optionalCosts :: [OptionalCost.OptionalCost],
    -- | CR 118.9: this face's printed alternative costs, which its controller
    -- MAY pay rather than the spell's mana cost (Fireblast).
    --
    -- A LIST of CANDIDATES the caster picks one from (CR 118.9a;
    -- Parun.Engine.Cost.costsFor). Each carries its OWN mana part (CR 118.6a):
    -- Fireblast's is Just [], a real, taxable {0}, not Nothing.
    --
    -- Printed only. An alternative cost an effect applies is in
    -- Parun.Types.CastOffer or Parun.Types.PlayerEffect's
    -- PayRatherThanManaCost, and one an effect grants the card is
    -- ProjectedCharacteristics.grantedAlternativeCosts;
    -- Parun.Engine.Cost.candidateCostsFor offers them all side by side.
    -- Flashback's rides its keyword, its gate being a ZONE (CR 702.34a). CR
    -- 118.9 is about SPELLS, so ActivatedAbility has none.
    --
    -- An ability (CR 113.6d), so Parun.Engine.Cost.candidateCostsGiven offers
    -- none once a layer-6 wipe is in force on the card where it lies (CR
    -- 613.1f).
    alternativeCosts :: [AlternativeCost.AlternativeCost],
    -- | CR 601.2f / 113.6d: this face's printed reductions of ITS OWN cost to
    -- cast (Thrasta, Tempest's Roar), every one of which applies.
    -- Parun.Types.CostReduction says why Face.playerAbilities cannot hold one.
    --
    -- Dropped when a layer-6 wipe is in force on the object (CR 113.6d,
    -- 613.1f). A GRANTED one is read off the projection instead
    -- (ProjectedCharacteristics.grantedCostReductions).
    costReductions :: [CostReduction.CostReduction]
  }
  deriving (Eq, Ord, Show)

-- | A face with nothing to say about its cost to cast.
none :: CastingCosts
none =
  MkCastingCosts
    { additionalCosts = [],
      additionalCostChoices = [],
      optionalCosts = [],
      alternativeCosts = [],
      costReductions = []
    }

-- | CR 709.4c / 702.140e: a split card's halves, or a merged permanent's
-- components, state every cost line each of them prints.
instance Semigroup CastingCosts where
  left <> right =
    MkCastingCosts
      { additionalCosts = additionalCosts left <> additionalCosts right,
        -- CR 118.8a: two choices are two announcements rather than one.
        --
        -- Unprinted: a split card whose halves both print one, whose option is
        -- bound per index into this list (Binding.additionalCostChosen);
        -- Parun.CardSpec's cardSplitsIndexedCosts keeps it out of card data.
        additionalCostChoices = additionalCostChoices left <> additionalCostChoices right,
        -- Unprinted: a split card whose halves both print one. Its count is
        -- bound per index into this list (Binding.optionalCostPaid), so the
        -- right half's first would read the left's; Parun.CardSpec's
        -- cardSplitsIndexedCosts keeps it out of card data.
        optionalCosts = optionalCosts left <> optionalCosts right,
        alternativeCosts = alternativeCosts left <> alternativeCosts right,
        costReductions = costReductions left <> costReductions right
      }

instance Monoid CastingCosts where
  mempty = none
