{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangedValueSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExchangedValue as ExchangedValue
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExchangedValue" $ do
  Spec.it s "LifeTotal" $
    CommonSpec.assertCodec
      s
      ExchangedValue.codec
      (ExchangedValue.LifeTotal (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"LifeTotal\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "Power" $
    CommonSpec.assertCodec
      s
      ExchangedValue.codec
      (ExchangedValue.Power (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"Power\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
  Spec.it s "BasePower" $
    CommonSpec.assertCodec
      s
      ExchangedValue.codec
      (ExchangedValue.BasePower (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"BasePower\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
  Spec.it s "Toughness" $
    CommonSpec.assertCodec
      s
      ExchangedValue.codec
      (ExchangedValue.Toughness (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"Toughness\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
