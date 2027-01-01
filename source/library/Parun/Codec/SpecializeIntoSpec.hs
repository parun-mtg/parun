{-# LANGUAGE Safe #-}

module Parun.Codec.SpecializeIntoSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SpecializeInto as SpecializeInto
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpecializeInto as SpecializeInto

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpecializeInto" $ do
  Spec.it s "into a form" $
    CommonSpec.assertCodec
      s
      SpecializeInto.codec
      (SpecializeInto.MkSpecializeInto {SpecializeInto.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")), SpecializeInto.form = Just (CardName.MkCardName (Text.pack "Alora, Cheerful Mastermind"))})
      " {\"form\":\"Alora, Cheerful Mastermind\",\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
  Spec.it s "unspecialize" $
    CommonSpec.assertCodec
      s
      SpecializeInto.codec
      (SpecializeInto.MkSpecializeInto {SpecializeInto.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became")), SpecializeInto.form = Nothing})
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"became\"}} "
