{-# LANGUAGE Safe #-}

module Parun.Codec.CopyStackObjectSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyStackObject as CopyStackObject
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyStackObject" $ do
  -- CR 707.10 alone: the copy keeps the original's targets, so the key that
  -- says otherwise is absent.
  Spec.it s "MkCopyStackObject, the original's targets: the key is omitted" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"}} "
  -- CR 707.10c, Twincast's second sentence.
  Spec.it s "MkCopyStackObject, new targets offered: it is written" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.ChosenByController CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"targets\":{\"type\":\"ChosenByController\"}} "
  -- CR 707.10d, Zada, Hedron Grinder's second sentence.
  Spec.it s "MkCopyStackObject, one copy per candidate: the candidates' ref rides in the payload" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) (CopyTargets.ForEach (ObjectRef.EachMatching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))) CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"targets\":{\"type\":\"ForEach\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}}}} "
  -- CR 702.40a, storm's "copy it for each": a count other than one is written.
  Spec.it s "MkCopyStackObject, a count: it is written" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.ChosenByController Quantity.PermanentsDiedThisTurn CopyStackObject.defaultCopier [] Nothing Nothing Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"targets\":{\"type\":\"ChosenByController\"},\"quantity\":{\"type\":\"PermanentsDiedThisTurn\"}} "
  -- CR 707.10, Meletis Charlatan's "the controller of target ... spell copies it".
  Spec.it s "MkCopyStackObject, another player copies it: the copier is written" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.ChosenByController CopyStackObject.defaultQuantity (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "spell"))) [] Nothing Nothing Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"targets\":{\"type\":\"ChosenByController\"},\"copier\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"spell\"}}} "
  -- CR 707.9b, Double Major's "except it isn't legendary".
  Spec.it s "MkCopyStackObject, an exception: it is written" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [CopyException.RemoveSupertypes (Set.singleton (Supertype.Listed ListedSupertype.Legendary))] Nothing Nothing Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"exceptions\":[{\"type\":\"RemoveSupertypes\",\"value\":[\"Legendary\"]}]} "
  -- Spinerock Tyrant's "those spells": the copies are bound for a later instruction.
  Spec.it s "MkCopyStackObject, a bound slot: it is written" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] (Just (SlotName.MkSlotName (Text.pack "copy"))) Nothing Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"slot\":\"copy\"} "
  -- Ertai's Meddling's "puts it onto the stack as a copy": the card is written.
  Spec.it s "MkCopyStackObject, a carrier: it is written" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card")))) Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"carrier\":{\"type\":\"InSlot\",\"value\":\"card\"}} "
  Spec.it s "MkCopyStackObject, a chapter: it is written" $
    CommonSpec.assertCodec
      s
      (CopyStackObject.codec Common.text)
      (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card"))) CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing (Just 2))
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"card\"},\"chapter\":2} "
