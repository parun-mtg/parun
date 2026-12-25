{-# LANGUAGE Safe #-}

module Parun.Codec.PutCounterOfEachKindSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PutCounterOfEachKind" $ do
  Spec.it s "MkPutCounterOfEachKind" $
    CommonSpec.assertCodec
      s
      PutCounterOfEachKind.codec
      ( PutCounterOfEachKind.MkPutCounterOfEachKind
          { PutCounterOfEachKind.among = CounterKindsFrom.KindsOn (ObjectRef.EachMatching (Filter.And [])),
            PutCounterOfEachKind.kinds = KindsPut.Every,
            PutCounterOfEachKind.onlyLacking = False,
            PutCounterOfEachKind.ref = ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "fish"))),
            PutCounterOfEachKind.tally = Nothing
          }
      )
      " {\"among\":{\"type\":\"KindsOn\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"And\",\"value\":[]}}},\"ref\":{\"type\":\"OneChosenAmong\",\"value\":{\"type\":\"InSlot\",\"value\":\"fish\"}}} "
  Spec.it s "MkPutCounterOfEachKind of one chosen kind, where lacking, counted" $
    CommonSpec.assertCodec
      s
      PutCounterOfEachKind.codec
      ( PutCounterOfEachKind.MkPutCounterOfEachKind
          { PutCounterOfEachKind.among = CounterKindsFrom.KindsOn (ObjectRef.EachMatching (Filter.And [])),
            PutCounterOfEachKind.kinds = KindsPut.OneChosen,
            PutCounterOfEachKind.onlyLacking = True,
            PutCounterOfEachKind.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PutCounterOfEachKind.tally = Just (SlotName.MkSlotName (Text.pack "put"))
          }
      )
      " {\"among\":{\"type\":\"KindsOn\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"And\",\"value\":[]}}},\"kinds\":{\"type\":\"OneChosen\"},\"onlyLacking\":true,\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"tally\":\"put\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PutCounterOfEachKind.codec
