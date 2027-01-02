{-# LANGUAGE Safe #-}

module Parun.Codec.RollDieSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollDie as RollDie
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.RollEnd as RollEnd
import qualified Parun.Types.RollExtreme as RollExtreme
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollDie" $ do
  -- CR 706.1a's N, and the slot CR 706.4's later text reads the result from.
  -- The instruction prints no modifier here, so the field is elided.
  Spec.it s "MkRollDie" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 20,
          RollDie.count = Quantity.Literal 1,
          RollDie.keep = Nothing,
          RollDie.modifier = Nothing,
          RollDie.reading = DiceReading.ChooseOne,
          RollDie.slot = SlotName.MkSlotName (Text.pack "result"),
          RollDie.other = Nothing,
          RollDie.roller = PlayerRef.Relative PlayerRelation.You,
          RollDie.extreme = Nothing,
          RollDie.store = Nothing,
          RollDie.emptying = False,
          RollDie.natural = Nothing
        }
      " {\"sides\":20,\"slot\":\"result\"} "
  -- CR 706.2's second sentence: the instruction's own modifier, which an
  -- always-absent optional field would round-trip vacuously.
  Spec.it s "MkRollDie with a modifier" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 20,
          RollDie.count = Quantity.Literal 1,
          RollDie.keep = Nothing,
          RollDie.modifier = Just (Quantity.Literal 3),
          RollDie.reading = DiceReading.ChooseOne,
          RollDie.slot = SlotName.MkSlotName (Text.pack "result"),
          RollDie.other = Nothing,
          RollDie.roller = PlayerRef.Relative PlayerRelation.You,
          RollDie.extreme = Nothing,
          RollDie.store = Nothing,
          RollDie.emptying = False,
          RollDie.natural = Nothing
        }
      " {\"modifier\":{\"type\":\"Literal\",\"value\":3},\"sides\":20,\"slot\":\"result\"} "
  -- CR 706.1's count beside CR 706.4's second reading, the Endeavor cycle's wire
  -- form: neither field elides here, and an always-defaulted field would
  -- round-trip vacuously.
  Spec.it s "two dice read for both results" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 6,
          RollDie.count = Quantity.Literal 2,
          RollDie.keep = Nothing,
          RollDie.modifier = Nothing,
          RollDie.reading = DiceReading.ChooseOne,
          RollDie.slot = SlotName.MkSlotName (Text.pack "chosen"),
          RollDie.other = Just (SlotName.MkSlotName (Text.pack "other")),
          RollDie.roller = PlayerRef.Relative PlayerRelation.You,
          RollDie.extreme = Nothing,
          RollDie.store = Nothing,
          RollDie.emptying = False,
          RollDie.natural = Nothing
        }
      " {\"count\":{\"type\":\"Literal\",\"value\":2},\"other\":\"other\",\"sides\":6,\"slot\":\"chosen\"} "
  -- CR 706.4's total, Neverwinter Hydra's wire form: the one reading that is
  -- not the elided choice, so it is what a dropped field would lose.
  Spec.it s "X dice read as their total" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 6,
          RollDie.count = Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")),
          RollDie.keep = Nothing,
          RollDie.modifier = Nothing,
          RollDie.reading = DiceReading.Total,
          RollDie.slot = SlotName.MkSlotName (Text.pack "total"),
          RollDie.other = Nothing,
          RollDie.roller = PlayerRef.Relative PlayerRelation.You,
          RollDie.extreme = Nothing,
          RollDie.store = Nothing,
          RollDie.emptying = False,
          RollDie.natural = Nothing
        }
      " {\"count\":{\"type\":\"InSlot\",\"value\":\"X\"},\"reading\":{\"type\":\"Total\"},\"sides\":6,\"slot\":\"total\"} "
  -- CR 706.1's roller and the players who rolled highest, Chaos Dragon's wire
  -- form: both fields elide everywhere else.
  Spec.it s "each player rolls, the highest bound" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 20,
          RollDie.count = Quantity.Literal 1,
          RollDie.keep = Nothing,
          RollDie.modifier = Nothing,
          RollDie.reading = DiceReading.ChooseOne,
          RollDie.slot = SlotName.MkSlotName (Text.pack "result"),
          RollDie.other = Nothing,
          RollDie.roller = PlayerRef.Relative PlayerRelation.AnyPlayer,
          RollDie.extreme = Just RollExtreme.MkRollExtreme {RollExtreme.end = RollEnd.Highest, RollExtreme.slot = SlotName.MkSlotName (Text.pack "highest")},
          RollDie.store = Nothing,
          RollDie.emptying = False,
          RollDie.natural = Nothing
        }
      " {\"extreme\":{\"end\":\"Highest\",\"slot\":\"highest\"},\"roller\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"sides\":20,\"slot\":\"result\"} "
  -- CR 706.8a's store, Centaur of Attention's wire form: the field elides
  -- everywhere else.
  Spec.it s "five dice stored on the permanent" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 6,
          RollDie.count = Quantity.Literal 5,
          RollDie.keep = Nothing,
          RollDie.modifier = Nothing,
          RollDie.reading = DiceReading.ChooseOne,
          RollDie.slot = SlotName.MkSlotName (Text.pack "result"),
          RollDie.other = Nothing,
          RollDie.roller = PlayerRef.Relative PlayerRelation.You,
          RollDie.extreme = Nothing,
          RollDie.store = Just (SlotName.MkSlotName (Text.pack "self")),
          RollDie.emptying = False,
          RollDie.natural = Nothing
        }
      " {\"count\":{\"type\":\"Literal\",\"value\":5},\"sides\":6,\"slot\":\"result\",\"store\":\"self\"} "
  -- CR 706.6's kept roll, Berserker's Frenzy's wire form: an always-defaulted
  -- field would round-trip vacuously.
  Spec.it s "two dice ignoring the lower" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 20,
          RollDie.count = Quantity.Literal 2,
          RollDie.keep = Just 1,
          RollDie.modifier = Nothing,
          RollDie.reading = DiceReading.ChooseOne,
          RollDie.slot = SlotName.MkSlotName (Text.pack "result"),
          RollDie.other = Nothing,
          RollDie.roller = PlayerRef.Relative PlayerRelation.You,
          RollDie.extreme = Nothing,
          RollDie.store = Nothing,
          RollDie.emptying = False,
          RollDie.natural = Nothing
        }
      " {\"count\":{\"type\":\"Literal\",\"value\":2},\"keep\":1,\"sides\":20,\"slot\":\"result\"} "
  -- CR 706.8a: Socketed Sprocketer, and CR 706.2's natural result beside it.
  Spec.it s "MkRollDie emptying the store and binding the natural result" $
    CommonSpec.assertCodec
      s
      RollDie.codec
      RollDie.MkRollDie
        { RollDie.sides = 6,
          RollDie.count = Quantity.Literal 1,
          RollDie.keep = Nothing,
          RollDie.modifier = Nothing,
          RollDie.reading = DiceReading.ChooseOne,
          RollDie.slot = SlotName.MkSlotName (Text.pack "result"),
          RollDie.other = Nothing,
          RollDie.roller = PlayerRef.Relative PlayerRelation.You,
          RollDie.extreme = Nothing,
          RollDie.store = Just (SlotName.MkSlotName (Text.pack "self")),
          RollDie.emptying = True,
          RollDie.natural = Just (SlotName.MkSlotName (Text.pack "natural"))
        }
      " {\"emptying\":true,\"natural\":\"natural\",\"sides\":6,\"slot\":\"result\",\"store\":\"self\"} "
