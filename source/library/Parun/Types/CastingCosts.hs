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
  { -- | CR 118.8: this face's printed additional costs, paid at the same time as
    -- the spell's mana cost (Village Rites). CR 118.8d: this does not change the
    -- card's mana cost, so Face.manaCost and every reader of mana value is
    -- unaffected.
    --
    -- CR 118.8c reads these through Parun.Engine.Cost.statesHiddenQuality, which is
    -- why a cost naming cards of a stated quality in a hidden zone (Magmatic
    -- Insight's discarded land) excuses a cast an effect instructs "if able".
    --
    -- MANDATORY, every one of them: an additional cost whose payment offers the
    -- caster a choice, or one that pays mana, rides 'additionalCostChoices'
    -- below, and an optional one paid a counted number of times
    -- 'optionalCosts'.
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 118.8 / 601.2b: this face's printed additional costs whose payment
    -- offers the caster a CHOICE -- Caustic Exhale's "behold a Dragon or pay
    -- {1}".
    --
    -- A SECOND field rather than a shape on the one above, because an option can
    -- be MANA: CR 601.2f splits a cost into a mana part and the non-mana
    -- components, a CostComponent is the second half alone, and "or pay {1}" is
    -- the first. Parun.Types.CostChoice carries the argument, and it is why a
    -- MANDATORY additional cost paying mana is a choice of one option here --
    -- Water Whip's "waterbend {5}" (CR 701.67b).
    --
    -- Every option applies on top of whichever candidate cost the caster
    -- announced, exactly as 'additionalCosts' does (CR 118.9d), which is why
    -- Parun.Engine.Cost.candidateCostsGiven expands the whole candidate list
    -- rather than the printed cost alone.
    additionalCostChoices :: [CostChoice.CostChoice],
    -- | CR 118.8b / 601.2b: this face's printed optional additional costs
    -- announced as a count -- Taste of Paradise's "you may pay {1}{G} any
    -- number of times", Undergrowth's "you may pay {2}{R}". Parun.Engine.Cast
    -- binds each count under Binding.optionalCostPaid, which "for each
    -- additional {1}{G} you paid" and "if this spell's additional cost was
    -- paid" read; no keyword offers them, so they never make a spell kicked
    -- (CR 702.33d).
    optionalCosts :: [OptionalCost.OptionalCost],
    -- | CR 118.9: this face's printed alternative costs, which its controller MAY
    -- pay rather than the spell's mana cost (Fireblast). CR 118.9c: this does not
    -- change the card's mana cost.
    --
    -- A LIST because a card may print more than one, not because more than one may
    -- be paid: CR 118.9a applies only one alternative cost to any one spell, which
    -- is what makes Parun.Engine.Cost.costsFor's list a list of CANDIDATES the
    -- caster picks from. Each carries its OWN mana part, which is how CR 118.6a's
    -- second sentence falls out of the shape -- Fireblast's is Just [], a real,
    -- taxable {0}, not Nothing, and Asmoranomardicadaistinaculdacar pays a {B/R}
    -- for a printed cost that is Nothing.
    --
    -- Printed-only, and deliberately so: an effect that APPLIES an alternative
    -- cost to a spell carries it elsewhere -- one-shot in Parun.Types.CastOffer,
    -- standing in Parun.Types.PlayerEffect's PayRatherThanManaCost --
    -- and one that GRANTS the card one rides the projection
    -- (ProjectedCharacteristics.grantedAlternativeCosts, Mine Security), and
    -- Parun.Engine.Cost.candidateCostsFor offers them all side by side. CR
    -- 118.9 is about SPELLS, so this lives on a face and never on
    -- ActivatedAbility -- a rules fact, not an elision.
    --
    -- An ability (CR 113.6d), so Parun.Engine.Cost.candidateCostsGiven offers
    -- none once a layer-6 wipe is in force on the card where it lies (CR
    -- 613.1f).
    --
    -- CONDITIONED only where the card states a condition (CR 611.3a), which is
    -- Parun.Types.AlternativeCost's own field. Rule 702.34a's flashback cost is
    -- still deliberately NOT one of these: its gate is a ZONE rather than a
    -- condition over game state, so it rides its keyword and
    -- Parun.Engine.Cost.costsFor offers it by zone.
    alternativeCosts :: [AlternativeCost.AlternativeCost],
    -- | CR 601.2f / 113.6d: this face's printed reductions of ITS OWN cost to
    -- cast -- Thrasta, Tempest's Roar's "This spell costs {3} less to cast for
    -- each other spell cast this turn". Parun.Types.CostReduction argues why
    -- Face.playerAbilities cannot hold one.
    --
    -- Dropped when a layer-6 wipe is in force on the object (CR 113.6d, 613.1f).
    -- A GRANTED one is read off the projection
    -- instead (ProjectedCharacteristics.grantedCostReductions).
    -- Parun.Engine.Cost.selfReductions is the one reader, and it folds both in
    -- alongside the CR 613.11 reductions other permanents generate, so CR
    -- 601.2f's "minus all cost reductions" is applied once over all of them.
    --
    -- A LIST because nothing in CR 601.2f caps how many such lines a face may
    -- print; every one of them applies (Edgewalker's ruling, one type over).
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
