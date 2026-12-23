{-# LANGUAGE Safe #-}

module Parun.Codec.SlotStepSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SlotStep as SlotStep
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SlotStep" $ do
  Spec.it s "MkSlotStep" $
    CommonSpec.assertCodec
      s
      SlotStep.codec
      (SlotStep.MkSlotStep (SlotName.MkSlotName (Text.pack "target")) KindStep.AnotherOrRemoveOne)
      " {\"slot\":\"target\",\"step\":\"AnotherOrRemoveOne\"} "

  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SlotStep.codec
