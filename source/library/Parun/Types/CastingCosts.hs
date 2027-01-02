{-# LANGUAGE Safe #-}

module Parun.Types.CastingCosts where

import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.OptionalCost as OptionalCost

-- | CR 118.8 / 118.9 / 601.2f: what a face's rules text says about the cost to
-- cast it, held by Parun.Types.Face and, copiable with that text (CR 707.2), by
-- Parun.Types.ProjectedCharacteristics.
data CastingCosts = MkCastingCosts
  { -- | CR 118.8: the face's MANDATORY additional costs, beside its mana cost (CR 118.8d).
    --
    -- One that offers a choice or pays mana rides 'additionalCostChoices', and
    -- an optional one 'optionalCosts'.
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 118.8 / 601.2b: the face's additional costs that offer the caster a CHOICE (CR 118.9d).
    --
    -- A mandatory additional cost paying MANA is a choice of one option here
    -- (CR 701.67b): a CostComponent is the non-mana half of a cost alone.
    additionalCostChoices :: [CostChoice.CostChoice],
    -- | CR 601.2h / 707.2: the card the spell becomes as each option of the first choice is paid.
    becomesAsPaid :: [CardName.CardName],
    -- | CR 118.8b / 601.2b: the face's printed optional additional costs, announced as a count.
    --
    -- No keyword offers them, so they never make a spell kicked (CR 702.33d).
    optionalCosts :: [OptionalCost.OptionalCost],
    -- | CR 118.9: the face's printed alternative costs, the caster picking one (CR 118.9a).
    --
    -- Each carries its OWN mana part (CR 118.6a): Just [] is a real, taxable
    -- {0}, not Nothing. Flashback's rides its keyword instead, its gate being a
    -- ZONE (CR 702.34a).
    --
    -- Printed only: one an effect grants the card is
    -- ProjectedCharacteristics.grantedAlternativeCosts.
    --
    -- An ability (CR 113.6d), so none is offered once a layer-6 wipe is in
    -- force on the card where it lies (CR 613.1f).
    alternativeCosts :: [AlternativeCost.AlternativeCost],
    -- | CR 601.2f / 113.6d: the face's printed reductions of ITS OWN cost, all of which apply.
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
      becomesAsPaid = [],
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
        becomesAsPaid = becomesAsPaid left <> becomesAsPaid right,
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
