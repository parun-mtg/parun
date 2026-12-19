{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CostReduction where

import qualified Data.Text as Text
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.CostDirection as CostDirection
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostDirection as CostDirection.Type
import qualified Parun.Types.CostReduction as CostReduction

-- | A bare object keyed by the record's field names, the shape
-- Parun.Codec.AppliedReduction takes.
--
-- 'amount' and 'perEach' are REQUIRED: Ertai's Scorn's fixed reduction spells
-- its Literal 1 'perEach' out rather than leaning on a default. An absent
-- 'condition' is Nothing, the unconditional reduction Thrasta prints; an absent
-- 'whichTargets' names no target, an absent 'noneTargeted' asks that one
-- target match it, and an absent 'direction' is Less, the
-- sentence every card but a "costs more" one prints. An absent 'components'
-- adds nothing but mana.
--
-- Unprinted: a self reduction taking off a non-mana component, refused here and
-- proved by Parun.Codec.CostReductionSpec's "refuses components on a reduction".
codec :: Codec.Codec CostReduction.CostReduction
codec =
  let check reduction
        | not (null (CostReduction.components reduction)),
          CostReduction.direction reduction == CostDirection.Type.Less =
            Left (Text.pack "CostReduction: components reduce nothing; only a More carries them")
        | otherwise = Right reduction
   in Fields.objectWith check $ do
        amount <- Fields.required "amount" ManaCost.codec CostReduction.amount
        components <- Fields.defaulted "components" [] (Common.list (CostComponent.codec Keyword.codec)) CostReduction.components
        perEach <- Fields.required "perEach" Quantity.codec CostReduction.perEach
        condition <- Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) CostReduction.condition
        whichTargets <- Fields.defaulted "whichTargets" Nothing (Common.maybe (Filter.codec Keyword.codec)) CostReduction.whichTargets
        noneTargeted <- Fields.defaulted "noneTargeted" False Common.boolean CostReduction.noneTargeted
        direction <- Fields.defaulted "direction" CostDirection.Type.Less CostDirection.codec CostReduction.direction
        pure
          CostReduction.MkCostReduction
            { CostReduction.amount = amount,
              CostReduction.components = components,
              CostReduction.perEach = perEach,
              CostReduction.condition = condition,
              CostReduction.whichTargets = whichTargets,
              CostReduction.noneTargeted = noneTargeted,
              CostReduction.direction = direction
            }
