{-# LANGUAGE Safe #-}

module Parun.Codec.ProducedTypeSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ProducedType as ProducedType
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ProducedType" $ do
  Spec.it s "OfType" $
    CommonSpec.assertCodec
      s
      ProducedType.codec
      (ProducedType.OfType ManaType.Colorless)
      " {\"type\":\"OfType\",\"value\":{\"type\":\"Colorless\"}} "
  Spec.it s "OfSlot" $
    CommonSpec.assertCodec
      s
      ProducedType.codec
      (ProducedType.OfSlot (SlotName.MkSlotName (Text.pack "thatManaSource")))
      " {\"type\":\"OfSlot\",\"value\":\"thatManaSource\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ProducedType.codec
