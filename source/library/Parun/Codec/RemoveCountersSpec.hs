{-# LANGUAGE Safe #-}

module Parun.Codec.RemoveCountersSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RemoveCounters as RemoveCounters
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RemoveCounters" $ do
  Spec.it s "MkRemoveCounters, all three keys" $
    CommonSpec.assertCodec
      s
      RemoveCounters.codec
      ( RemoveCounters.MkRemoveCounters
          { RemoveCounters.kind = CounterKind.PlusOnePlusOne,
            RemoveCounters.quantity = Quantity.Literal 1,
            RemoveCounters.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            RemoveCounters.tally = Nothing
          }
      )
      " {\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RemoveCounters.codec
