{-# LANGUAGE Safe #-}

module Parun.Codec.CastingCosts where

import qualified Parun.Codec.AlternativeCost as AlternativeCost
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CostChoice as CostChoice
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.CostReduction as CostReduction
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.OptionalCost as OptionalCost
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastingCosts as CastingCosts

-- | The keys alone, which Parun.Codec.Face and
-- Parun.Codec.ProjectedCharacteristics write into their own objects.
fields :: Fields.Fields CastingCosts.CastingCosts CastingCosts.CastingCosts
fields =
  CastingCosts.MkCastingCosts
    <$> Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) CastingCosts.additionalCosts
    -- CR 118.8 / 601.2b: an additional cost whose payment offers the caster a
    -- choice, each option a whole Cost because an option can be mana
    -- (Parun.Types.CostChoice).
    <*> Fields.defaulted "additionalCostChoices" [] (Common.list CostChoice.codec) CastingCosts.additionalCostChoices
    <*> Fields.defaulted "becomesAsPaid" [] (Common.list CardName.codec) CastingCosts.becomesAsPaid
    -- CR 118.8b: an optional additional cost the face prints, paid up to its
    -- limit (Parun.Types.OptionalCost).
    <*> Fields.defaulted "optionalCosts" [] (Common.list OptionalCost.codec) CastingCosts.optionalCosts
    <*> Fields.defaulted "alternativeCosts" [] (Common.list AlternativeCost.codec) CastingCosts.alternativeCosts
    -- CR 601.2f: the reductions this face applies to its own cost to cast
    -- (Parun.Types.CostReduction).
    <*> Fields.defaulted "costReductions" [] (Common.list CostReduction.codec) CastingCosts.costReductions
