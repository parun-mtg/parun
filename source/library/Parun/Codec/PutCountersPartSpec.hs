{-# LANGUAGE Safe #-}

module Parun.Codec.PutCountersPartSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PutCountersPart as PutCountersPart
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PutCountersPart" $ do
  Spec.it s "MkPutCountersPart" $
    CommonSpec.assertCodec
      s
      PutCountersPart.codec
      ( PutCountersPart.MkPutCountersPart
          { PutCountersPart.kind = CounterKind.Keyword Keyword.Lifelink,
            PutCountersPart.alternatives = [],
            PutCountersPart.quantity = Quantity.Literal 1,
            PutCountersPart.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))
          }
      )
      " {\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Lifelink\"}},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "MkPutCountersPart, a choice of kinds" $
    CommonSpec.assertCodec
      s
      PutCountersPart.codec
      ( PutCountersPart.MkPutCountersPart
          { PutCountersPart.kind = CounterKind.Keyword Keyword.Lifelink,
            PutCountersPart.alternatives = [CounterKind.Keyword Keyword.Vigilance],
            PutCountersPart.quantity = Quantity.Literal 1,
            PutCountersPart.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))
          }
      )
      " {\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Lifelink\"}},\"alternatives\":[{\"type\":\"Keyword\",\"value\":{\"type\":\"Vigilance\"}}],\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PutCountersPart.codec
