{-# LANGUAGE Safe #-}

module Parun.Codec.EntryControllerSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryController as EntryController
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryDivision as EntryDivision
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryController" $ do
  Spec.it s "Instructed" $
    CommonSpec.assertCodec
      s
      EntryController.codec
      (EntryController.Instructed (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Instructed\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "EachOwner" $
    CommonSpec.assertCodec s EntryController.codec EntryController.EachOwner " {\"type\":\"EachOwner\"} "
  Spec.it s "Under" $
    CommonSpec.assertCodec
      s
      EntryController.codec
      (EntryController.Stated (Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "opponent")))))
      " {\"type\":\"Under\",\"value\":{\"type\":\"InSlot\",\"value\":\"opponent\"}} "
  Spec.it s "Owner" $
    CommonSpec.assertCodec s EntryController.codec (EntryController.Stated Nothing) " {\"type\":\"Owner\"} "
  Spec.it s "Divided" $
    CommonSpec.assertCodec
      s
      EntryController.codec
      (EntryController.Divided (EntryDivision.MkEntryDivision (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "searcher"))) (SlotName.MkSlotName (Text.pack "given")) (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"Divided\",\"value\":{\"putter\":{\"type\":\"InSlot\",\"value\":\"searcher\"},\"slot\":\"given\",\"under\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EntryController.codec
