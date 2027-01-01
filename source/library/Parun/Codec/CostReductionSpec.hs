{-# LANGUAGE Safe #-}

module Parun.Codec.CostReductionSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostReduction as CostReduction
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Count as Count
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostReduction" $ do
  -- CR 601.2f, as Thrasta, Tempest's Roar costs {3} less for each other spell
  -- cast this turn.
  Spec.it s "MkCostReduction" $
    CommonSpec.assertCodec
      s
      CostReduction.codec
      ( CostReduction.MkCostReduction
          { CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 3],
            CostReduction.components = [],
            CostReduction.perEach =
              Quantity.Count
                Count.MkCount
                  { Count.scope = Scope.InHistory (EventShape.SpellCast CastWindow.ThisTurn),
                    Count.filter = Filter.And [],
                    Count.aggregation = Aggregation.Members
                  },
            CostReduction.condition = Nothing,
            CostReduction.whichTargets = Nothing,
            CostReduction.noneTargeted = False,
            CostReduction.direction = CostDirection.Less
          }
      )
      " {\"amount\":[{\"type\":\"Generic\",\"value\":3}],\"perEach\":{\"type\":\"Count\",\"value\":{\"scope\":{\"type\":\"InHistory\",\"value\":{\"type\":\"SpellCast\",\"value\":\"ThisTurn\"}},\"filter\":{\"type\":\"And\",\"value\":[]},\"aggregation\":{\"type\":\"Members\"}}}} "
  -- CR 601.2f, as Ertai's Scorn costs {U} less if an opponent cast two or more
  -- spells this turn.
  Spec.it s "with a condition" $
    CommonSpec.assertCodec
      s
      CostReduction.codec
      ( CostReduction.MkCostReduction
          { CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 1],
            CostReduction.components = [],
            CostReduction.perEach = Quantity.Literal 1,
            CostReduction.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Literal 2) Comparison.AtLeast (Quantity.Literal 3))),
            CostReduction.whichTargets = Nothing,
            CostReduction.noneTargeted = False,
            CostReduction.direction = CostDirection.Less
          }
      )
      " {\"amount\":[{\"type\":\"Generic\",\"value\":1}],\"perEach\":{\"type\":\"Literal\",\"value\":1},\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":2},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":3}}}} "
  -- CR 601.2c / 601.2f, as Bury in Books costs {2} less if it targets an
  -- attacking creature.
  Spec.it s "with a target filter" $
    CommonSpec.assertCodec
      s
      CostReduction.codec
      ( CostReduction.MkCostReduction
          { CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 2],
            CostReduction.components = [],
            CostReduction.perEach = Quantity.Literal 1,
            CostReduction.condition = Nothing,
            CostReduction.whichTargets = Just (Filter.IsAttacking Nothing),
            CostReduction.noneTargeted = False,
            CostReduction.direction = CostDirection.Less
          }
      )
      " {\"amount\":[{\"type\":\"Generic\",\"value\":2}],\"perEach\":{\"type\":\"Literal\",\"value\":1},\"whichTargets\":{\"type\":\"IsAttacking\"}} "
  -- CR 601.2f, as Dragon's Prey costs {2} more if it targets a Dragon.
  Spec.it s "costing more" $
    CommonSpec.assertCodec
      s
      CostReduction.codec
      ( CostReduction.MkCostReduction
          { CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 2],
            CostReduction.components = [],
            CostReduction.perEach = Quantity.Literal 1,
            CostReduction.condition = Nothing,
            CostReduction.whichTargets = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Dragon)),
            CostReduction.noneTargeted = False,
            CostReduction.direction = CostDirection.More
          }
      )
      " {\"amount\":[{\"type\":\"Generic\",\"value\":2}],\"perEach\":{\"type\":\"Literal\",\"value\":1},\"whichTargets\":{\"type\":\"HasSubtype\",\"value\":\"Dragon\"},\"direction\":\"More\"} "
  -- CR 601.2c / 601.2f, a sentence costing {8} more unless the spell targets a
  -- Dragon, Mavinda, Students' Advocate's shape.
  Spec.it s "unless it targets" $
    CommonSpec.assertCodec
      s
      CostReduction.codec
      ( CostReduction.MkCostReduction
          { CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 8],
            CostReduction.components = [],
            CostReduction.perEach = Quantity.Literal 1,
            CostReduction.condition = Nothing,
            CostReduction.whichTargets = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Dragon)),
            CostReduction.noneTargeted = True,
            CostReduction.direction = CostDirection.More
          }
      )
      " {\"amount\":[{\"type\":\"Generic\",\"value\":8}],\"perEach\":{\"type\":\"Literal\",\"value\":1},\"whichTargets\":{\"type\":\"HasSubtype\",\"value\":\"Dragon\"},\"noneTargeted\":true,\"direction\":\"More\"} "
  -- CR 601.2f, as Phyrexian Purge costs 3 life more for each target.
  Spec.it s "adding life" $
    CommonSpec.assertCodec
      s
      CostReduction.codec
      ( CostReduction.MkCostReduction
          { CostReduction.amount = ManaCost.MkManaCost [],
            CostReduction.components = [CostComponent.PayLife (CostAmount.Fixed 3)],
            CostReduction.perEach = Quantity.BoundCount (SlotName.MkSlotName (Text.pack "targets")),
            CostReduction.condition = Nothing,
            CostReduction.whichTargets = Nothing,
            CostReduction.noneTargeted = False,
            CostReduction.direction = CostDirection.More
          }
      )
      " {\"amount\":[],\"components\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":3}}],\"perEach\":{\"type\":\"BoundCount\",\"value\":\"targets\"},\"direction\":\"More\"} "
  -- Unprinted: a self reduction taking off a non-mana component, so refused.
  Spec.it s "refuses components on a reduction" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostReduction.codec =<< Common.parse (Text.pack "{\"amount\":[],\"components\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":3}}],\"perEach\":{\"type\":\"Literal\",\"value\":1}}")))
      "expected a decode failure"
