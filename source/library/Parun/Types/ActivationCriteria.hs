{-# LANGUAGE Safe #-}

module Parun.Types.ActivationCriteria where

import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ProhibitedCost as ProhibitedCost

-- | What narrows a Parun.Types.CostModifier to SOME of the activated abilities
-- of a matching source: facts about the ABILITY, which the source Filter cannot
-- answer. Nothing in every Maybe field and EveryCost is every activated
-- ability.
--
-- Parametric in the keyword to avoid a module cycle: Filter.IsActivatedAbility
-- carries one, and Keyword names Filter.
data ActivationCriteria keyword = MkActivationCriteria
  { -- | Only an ability under this rule-702 keyword (Parun.Types.ActivatedAbility.keyword).
    grantedBy :: Maybe (KeywordDesignator.KeywordDesignator keyword),
    -- | CR 605.1a: only mana abilities, or only the others.
    whichKind :: Maybe AbilityKind.AbilityKind,
    -- | CR 606.2: only loyalty abilities, or only the others.
    whichLoyalty :: Maybe LoyaltyKind.LoyaltyKind,
    -- | Only the ability of this Parun.Types.ActivatedAbility.name (CR 602.2b, 601.2f).
    whichAbility :: Maybe AbilityName.AbilityName,
    -- | CR 602.1a / 107.5: which printed activation costs it reaches.
    whichCost :: ProhibitedCost.ProhibitedCost,
    -- | CR 602.1b: whether these words are part of the keyword ability `grantedBy` names.
    --
    -- It names that keyword whole, so one of its family the source was granted
    -- keeps its cost (CR 113.2c). Read of a Parun.Types.CostModifier alone.
    thisAbility :: Bool
  }
  deriving (Eq, Ord, Show)
