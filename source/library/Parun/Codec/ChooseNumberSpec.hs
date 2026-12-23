{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseNumberSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChooseNumber as ChooseNumber
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChooseNumber" $ do
  Spec.it s "unbounded" $
    CommonSpec.assertCodec
      s
      ChooseNumber.codec
      (ChooseNumber.MkChooseNumber (SlotName.MkSlotName (Text.pack "number")) 0 Nothing (PlayerRef.Relative PlayerRelation.You) CardSelection.ByChoice)
      " {\"slot\":\"number\"} "
  -- Mindblaze's "a number greater than 0".
  Spec.it s "a floor" $
    CommonSpec.assertCodec
      s
      ChooseNumber.codec
      (ChooseNumber.MkChooseNumber (SlotName.MkSlotName (Text.pack "number")) 1 Nothing (PlayerRef.Relative PlayerRelation.You) CardSelection.ByChoice)
      " {\"slot\":\"number\",\"least\":1} "
  Spec.it s "bounded" $
    CommonSpec.assertCodec
      s
      ChooseNumber.codec
      (ChooseNumber.MkChooseNumber (SlotName.MkSlotName (Text.pack "drawn")) 0 (Just (Quantity.Literal 4)) (PlayerRef.Relative PlayerRelation.You) CardSelection.ByChoice)
      " {\"slot\":\"drawn\",\"upTo\":{\"type\":\"Literal\",\"value\":4}} "
  Spec.it s "a chooser other than you" $
    CommonSpec.assertCodec
      s
      ChooseNumber.codec
      (ChooseNumber.MkChooseNumber (SlotName.MkSlotName (Text.pack "drawn")) 0 (Just (Quantity.Literal 2)) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player"))) CardSelection.ByChoice)
      " {\"slot\":\"drawn\",\"upTo\":{\"type\":\"Literal\",\"value\":2},\"chooser\":{\"type\":\"InSlot\",\"value\":\"player\"}} "
  Spec.it s "at random" $
    CommonSpec.assertCodec
      s
      ChooseNumber.codec
      (ChooseNumber.MkChooseNumber (SlotName.MkSlotName (Text.pack "damage")) 0 (Just (Quantity.Literal 4)) (PlayerRef.Relative PlayerRelation.You) CardSelection.AtRandom)
      " {\"slot\":\"damage\",\"upTo\":{\"type\":\"Literal\",\"value\":4},\"selection\":\"AtRandom\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChooseNumber.codec
