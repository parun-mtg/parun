{-# LANGUAGE Safe #-}

module Parun.Codec.CostChangeSpec where

import qualified Data.Either as Either
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostChange as CostChange
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange.Type
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.WithCounters as WithCounters

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostChange" $ do
  Spec.it s "Increase, Thalia's" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Increase (ManaCost.MkManaCost [ManaSymbol.Generic 2]))
      " {\"type\":\"Increase\",\"value\":[{\"type\":\"Generic\",\"value\":2}]} "
  Spec.it s "Increase, Derelor's" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Increase (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Black)]))
      " {\"type\":\"Increase\",\"value\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Black\"}}]} "
  -- The rules' defaults, no floor and CR 118.7b-d's spill, write no key.
  Spec.it s "Reduce, Sapphire Medallion's" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Reduce (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic 1]) 0 Nothing []))
      " {\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":1}]}} "
  Spec.it s "Reduce, by one of two amounts" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Reduce (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic 1]) 0 Nothing [ManaCost.MkManaCost [ManaSymbol.Generic 2]]))
      " {\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":1}],\"orElse\":[[{\"type\":\"Generic\",\"value\":2}]]}} "
  Spec.it s "Reduce, Edgewalker's coloured mana only" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Reduce (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.White)]) 0 (Just (ManaFilter.NotOfType ManaType.Colorless)) []))
      " {\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"White\"}}],\"reducesOnly\":{\"type\":\"NotOfType\",\"value\":{\"type\":\"Colorless\"}}}} "
  Spec.it s "Reduce, Heartstone's floor" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Reduce (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic 1]) 1 Nothing []))
      " {\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":1}],\"atLeast\":1}} "
  -- A scale of Once writes no key.
  Spec.it s "Add, Brutal Suppression's" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Add (CostAddition.MkCostAddition [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.HasCardType CardType.Land) Set.empty)] CostScale.Once Nothing Nothing Nothing))
      " {\"type\":\"Add\",\"value\":{\"components\":[{\"type\":\"Sacrifice\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}}]}} "
  Spec.it s "Add, Drought's scale" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Add (CostAddition.MkCostAddition [] (CostScale.PerColoredSymbol Color.Black) Nothing Nothing Nothing))
      " {\"type\":\"Add\",\"value\":{\"components\":[],\"scale\":{\"type\":\"PerColoredSymbol\",\"value\":\"Black\"}}} "
  Spec.it s "Add, Defiler of Dreams' optional life with its reduction" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Add (CostAddition.MkCostAddition [CostComponent.PayLife (CostAmount.Fixed 2)] CostScale.Once (Just (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Blue)]) 0 (Just (ManaFilter.OfType (ManaType.Colored Color.Blue))) [])) Nothing Nothing))
      " {\"type\":\"Add\",\"value\":{\"components\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":2}}],\"optional\":{\"amount\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}],\"reducesOnly\":{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}}}} "
  Spec.it s "Add, Chorus of the Conclave's optional mana with its entry counters" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Add (CostAddition.MkCostAddition [CostComponent.PayManaCostOf (ManaCostSource.Amount (CostAmount.Announced manaPaid))] CostScale.Once (Just (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost []) 0 Nothing [])) (Just (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.InSlot manaPaid))) Nothing))
      " {\"type\":\"Add\",\"value\":{\"components\":[{\"type\":\"PayManaCostOf\",\"value\":{\"type\":\"Amount\",\"value\":{\"type\":\"Announced\",\"value\":\"manaPaid\"}}}],\"optional\":{\"amount\":[]},\"entersWith\":[{\"count\":{\"type\":\"InSlot\",\"value\":\"manaPaid\"},\"kind\":{\"type\":\"PlusOnePlusOne\"}}]}} "
  Spec.it s "Add, Jace's Bloomburrow's optional mana with its delayed ability" $
    CommonSpec.assertCodec
      s
      CostChange.codec
      (CostChange.Type.Add (CostAddition.MkCostAddition [CostComponent.PayManaCostOf (ManaCostSource.Amount (CostAmount.Fixed 3))] CostScale.Once (Just (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost []) 0 Nothing [])) Nothing (Just (AbilityName.MkAbilityName (Text.pack "bite")))))
      " {\"type\":\"Add\",\"value\":{\"components\":[{\"type\":\"PayManaCostOf\",\"value\":{\"type\":\"Amount\",\"value\":{\"type\":\"Fixed\",\"value\":3}}}],\"optional\":{\"amount\":[]},\"arms\":\"bite\"}} "
  Spec.it s "rejects a delayed ability on an owed addition" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostChange.codec =<< Common.parse (Text.pack "{\"type\":\"Add\",\"value\":{\"components\":[],\"arms\":\"bite\"}}")))
      "expected a decode failure"
  Spec.it s "rejects entry counters on an owed addition" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostChange.codec =<< Common.parse (Text.pack "{\"type\":\"Add\",\"value\":{\"components\":[],\"entersWith\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}}]}}")))
      "expected a decode failure"
  Spec.it s "rejects a Produced confinement" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostChange.codec =<< Common.parse (Text.pack "{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":1}],\"reducesOnly\":{\"type\":\"Produced\",\"value\":\"Snow\"}}}")))
      "expected a decode failure"

manaPaid :: SlotName.SlotName
manaPaid = SlotName.MkSlotName (Text.pack "manaPaid")
