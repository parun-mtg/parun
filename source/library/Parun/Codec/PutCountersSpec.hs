{-# LANGUAGE Safe #-}

module Parun.Codec.PutCountersSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PutCounters as PutCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PutCounters" $ do
  -- An ObjectRef and not a bare slot, which is what lets Renegade Krasis' swept
  -- set be written (CR 115.10a).
  Spec.it s "MkPutCounters, all three keys" $
    CommonSpec.assertCodec
      s
      PutCounters.codec
      ( PutCounters.MkPutCounters
          { PutCounters.kind = CounterKind.PlusOnePlusOne,
            PutCounters.alternatives = [],
            PutCounters.quantity = Quantity.Literal 1,
            PutCounters.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PutCounters.totalAtMost = Nothing,
            PutCounters.slot = Nothing,
            PutCounters.putter = Nothing,
            PutCounters.also = []
          }
      )
      " {\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "MkPutCounters, a limit on the total" $
    CommonSpec.assertCodec
      s
      PutCounters.codec
      ( PutCounters.MkPutCounters
          { PutCounters.kind = CounterKind.PlusOnePlusOne,
            PutCounters.alternatives = [],
            PutCounters.quantity = Quantity.Literal 1,
            PutCounters.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PutCounters.totalAtMost = Just 7,
            PutCounters.slot = Nothing,
            PutCounters.putter = Nothing,
            PutCounters.also = []
          }
      )
      " {\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"totalAtMost\":7} "
  Spec.it s "MkPutCounters, the placed permanents bound" $
    CommonSpec.assertCodec
      s
      PutCounters.codec
      ( PutCounters.MkPutCounters
          { PutCounters.kind = CounterKind.PlusOnePlusOne,
            PutCounters.alternatives = [],
            PutCounters.quantity = Quantity.Literal 1,
            PutCounters.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PutCounters.totalAtMost = Nothing,
            PutCounters.slot = Just (SlotName.MkSlotName (Text.pack "placed")),
            PutCounters.putter = Nothing,
            PutCounters.also = []
          }
      )
      " {\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"slot\":\"placed\"} "
  Spec.it s "MkPutCounters, a choice of kinds" $
    CommonSpec.assertCodec
      s
      PutCounters.codec
      ( PutCounters.MkPutCounters
          { PutCounters.kind = CounterKind.Keyword Keyword.Reach,
            PutCounters.alternatives = [CounterKind.Keyword Keyword.Vigilance, CounterKind.Keyword Keyword.Trample],
            PutCounters.quantity = Quantity.Literal 1,
            PutCounters.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "token")),
            PutCounters.totalAtMost = Nothing,
            PutCounters.slot = Nothing,
            PutCounters.putter = Nothing,
            PutCounters.also = []
          }
      )
      " {\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Reach\"}},\"alternatives\":[{\"type\":\"Keyword\",\"value\":{\"type\":\"Vigilance\"}},{\"type\":\"Keyword\",\"value\":{\"type\":\"Trample\"}}],\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"token\"}} "
  Spec.it s "MkPutCounters, a second kind in the same action" $
    CommonSpec.assertCodec
      s
      PutCounters.codec
      ( PutCounters.MkPutCounters
          { PutCounters.kind = CounterKind.PlusOnePlusOne,
            PutCounters.alternatives = [],
            PutCounters.quantity = Quantity.Literal 1,
            PutCounters.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PutCounters.totalAtMost = Nothing,
            PutCounters.slot = Nothing,
            PutCounters.putter = Nothing,
            PutCounters.also = [PutCountersPart.MkPutCountersPart (CounterKind.Keyword Keyword.Lifelink) [] (Quantity.Literal 1) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))]
          }
      )
      " {\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"also\":[{\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Lifelink\"}},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}]} "
  let refuses extra =
        Spec.assertBool
          s
          (Either.isLeft (Codec.decode PutCounters.codec =<< Common.parse (Text.pack ("{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"also\":[{\"kind\":{\"type\":\"Stun\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}]" <> extra <> "}"))))
          "expected a decode failure"
  -- Unprinted: further placements beside a limit or a slot, so refused.
  Spec.it s "rejects also beside totalAtMost" $ refuses ",\"totalAtMost\":7"
  Spec.it s "rejects also beside slot" $ refuses ",\"slot\":\"placed\""
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PutCounters.codec
