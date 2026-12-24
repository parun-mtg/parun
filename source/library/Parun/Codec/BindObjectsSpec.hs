{-# LANGUAGE Safe #-}

module Parun.Codec.BindObjectsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BindObjects as BindObjects
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BindObjects" $ do
  Spec.it s "round-trips" $
    CommonSpec.assertCodec
      s
      BindObjects.codec
      (BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "revealed")), BindObjects.slot = SlotName.MkSlotName (Text.pack "chosenPile"), BindObjects.act = Nothing})
      " {\"objects\":{\"type\":\"InSlot\",\"value\":\"revealed\"},\"slot\":\"chosenPile\"} "
  Spec.it s "round-trips an act" $
    CommonSpec.assertCodec
      s
      BindObjects.codec
      (BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "revealed")), BindObjects.slot = SlotName.MkSlotName (Text.pack "chosenPile"), BindObjects.act = Just PickedAct.PutOntoBattlefield})
      " {\"objects\":{\"type\":\"InSlot\",\"value\":\"revealed\"},\"slot\":\"chosenPile\",\"act\":\"PutOntoBattlefield\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BindObjects.codec
