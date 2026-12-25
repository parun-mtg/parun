{-# LANGUAGE Safe #-}

module Parun.Codec.PutCountersFromSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PutCountersFrom as PutCountersFrom
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PutCountersFrom" $ do
  -- No count: CR 122.8's per-kind tally is what crosses. `kind` defaults to the
  -- whole tally -- rule 122.8's second sentence -- so it writes no key here.
  Spec.it s "MkPutCountersFrom, no kind named" $
    CommonSpec.assertCodec
      s
      PutCountersFrom.codec
      ( PutCountersFrom.MkPutCountersFrom
          { PutCountersFrom.from = SlotName.MkSlotName (Text.pack "self"),
            PutCountersFrom.kind = Nothing,
            PutCountersFrom.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PutCountersFrom.putter = Nothing
          }
      )
      " {\"from\":\"self\",\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 122.8's third sentence, the kind written down.
  Spec.it s "MkPutCountersFrom, a kind named" $
    CommonSpec.assertCodec
      s
      PutCountersFrom.codec
      ( PutCountersFrom.MkPutCountersFrom
          { PutCountersFrom.from = SlotName.MkSlotName (Text.pack "self"),
            PutCountersFrom.kind = Just CounterKind.PlusOnePlusOne,
            PutCountersFrom.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PutCountersFrom.putter = Nothing
          }
      )
      " {\"from\":\"self\",\"kind\":{\"type\":\"PlusOnePlusOne\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "MkPutCountersFrom, a putter named" $
    CommonSpec.assertCodec
      s
      PutCountersFrom.codec
      ( PutCountersFrom.MkPutCountersFrom
          { PutCountersFrom.from = SlotName.MkSlotName (Text.pack "thoseKinds"),
            PutCountersFrom.kind = Nothing,
            PutCountersFrom.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")),
            PutCountersFrom.putter = Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPutter")))
          }
      )
      " {\"from\":\"thoseKinds\",\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"},\"putter\":{\"type\":\"InSlot\",\"value\":\"thatPutter\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PutCountersFrom.codec
