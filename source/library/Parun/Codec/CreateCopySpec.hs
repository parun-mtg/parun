{-# LANGUAGE Safe #-}

module Parun.Codec.CreateCopySpec where

import qualified Data.Map as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CreateCopy as CreateCopy
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CreateCopy" $ do
  -- A count of one is the default, so a card that mints a single copy writes
  -- the original alone.
  Spec.it s "MkCreateCopy, a single copy: the count is omitted" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield)
      " {\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- Kicked Rite of Replication's five.
  Spec.it s "MkCreateCopy, a count above one: it is written" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 5) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield)
      " {\"quantity\":{\"type\":\"Literal\",\"value\":5},\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- Littjara Mirrorlake's "except it enters with an additional +1/+1 counter on
  -- it": CR 122.6's rider on the copy opcode, elided above when it is CR 110.5b's
  -- default.
  Spec.it s "MkCreateCopy, the counters the copy enters with" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.unconditional CounterKind.PlusOnePlusOne) (Quantity.Literal 1)} Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield)
      " {\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"riders\":{\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}}]}} "
  -- Flamerush Rider's "tapped and attacking", and the slot its delayed exile
  -- names (CR 603.7c).
  Spec.it s "MkCreateCopy, tapped and attacking, with a bound slot" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped, EntryRiders.attacking = Just EntryAttack.Chosen} (Just (SlotName.MkSlotName (Text.pack "token"))) [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield)
      " {\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"riders\":{\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}},\"slot\":\"token\"} "
  Spec.it s "MkCreateCopy, linked to its source" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) True Nothing Zone.Battlefield)
      " {\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"linked\":true} "
  Spec.it s "MkCreateCopy, linking the exiled cards to the token" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False (Just (SlotName.MkSlotName (Text.pack "exiled"))) Zone.Battlefield)
      " {\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"linkExiled\":\"exiled\"} "
  -- CR 111.2: Echocasting Symposium's "target player creates", the key written
  -- only when the creator is not CR 109.5's "you".
  Spec.it s "MkCreateCopy, a creator other than you" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player"))) False Nothing Zone.Battlefield)
      " {\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"creator\":{\"type\":\"InSlot\",\"value\":\"player\"}} "
  Spec.it s "MkCreateCopy, into exile" $
    CommonSpec.assertCodec
      s
      (CreateCopy.codec Common.text Common.text)
      (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Exile)
      " {\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"zone\":\"Exile\"} "
