{-# LANGUAGE Safe #-}

module Parun.Codec.DivideSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Divide as Divide
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Divide" $ do
  let slot = SlotName.MkSlotName . Text.pack
  Spec.it s "the default chooser and fewest are omitted" $
    CommonSpec.assertCodec
      s
      Divide.codec
      (Divide.MkDivide (Quantity.Literal 3) (ObjectRef.InSlot (slot "wolves")) (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 0) (slot "split"))
      " {\"quantity\":{\"type\":\"Literal\",\"value\":3},\"among\":{\"type\":\"InSlot\",\"value\":\"wolves\"},\"slot\":\"split\"} "
  Spec.it s "another chooser is written" $
    CommonSpec.assertCodec
      s
      Divide.codec
      (Divide.MkDivide (Quantity.Literal 3) (ObjectRef.InSlot (slot "wolves")) (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "target")) (Quantity.Literal 0) (slot "split"))
      " {\"quantity\":{\"type\":\"Literal\",\"value\":3},\"among\":{\"type\":\"InSlot\",\"value\":\"wolves\"},\"chooser\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"target\"}},\"slot\":\"split\"} "
  Spec.it s "another fewest is written" $
    CommonSpec.assertCodec
      s
      Divide.codec
      (Divide.MkDivide (Quantity.Literal 3) (ObjectRef.InSlot (slot "wolves")) (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) (slot "split"))
      " {\"quantity\":{\"type\":\"Literal\",\"value\":3},\"among\":{\"type\":\"InSlot\",\"value\":\"wolves\"},\"fewest\":{\"type\":\"Literal\",\"value\":1},\"slot\":\"split\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Divide.codec
