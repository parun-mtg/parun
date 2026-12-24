{-# LANGUAGE Safe #-}

module Parun.Codec.AnotherCounterSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AnotherCounter as AnotherCounter
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AnotherCounter" $ do
  Spec.it s "Proliferated carries the slot it binds" $
    CommonSpec.assertCodec s AnotherCounter.codec (AnotherCounter.Proliferated (SlotName.MkSlotName (Text.pack "countered"))) " {\"type\":\"Proliferated\",\"value\":\"countered\"} "
  Spec.it s "EachKind carries its slot and step" $
    CommonSpec.assertCodec s AnotherCounter.codec (AnotherCounter.EachKind (SlotStep.MkSlotStep (SlotName.MkSlotName (Text.pack "target")) KindStep.Another)) " {\"type\":\"EachKind\",\"value\":{\"slot\":\"target\",\"step\":\"Another\"}} "
  Spec.it s "ChosenKind carries its slot and step" $
    CommonSpec.assertCodec s AnotherCounter.codec (AnotherCounter.ChosenKind (SlotStep.MkSlotStep (SlotName.MkSlotName (Text.pack "target")) KindStep.AnotherOrRemoveOne)) " {\"type\":\"ChosenKind\",\"value\":{\"slot\":\"target\",\"step\":\"AnotherOrRemoveOne\"}} "
