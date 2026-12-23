{-# LANGUAGE Safe #-}

module Parun.Codec.DestroySpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Destroy as Destroy
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Destroy" $ do
  -- CR 701.8's count is bound into a slot only when a later effect of the
  -- same resolution reads it, so the key is absent here and present below.
  Spec.it s "MkDestroy, no bound slot: the key is omitted" $
    CommonSpec.assertCodec
      s
      Destroy.codec
      (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Regenerability.Regenerable Nothing Nothing Nothing)
      " {\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"regenerability\":\"Regenerable\"} "
  Spec.it s "MkDestroy, a bound slot: the key is written" $
    CommonSpec.assertCodec
      s
      Destroy.codec
      (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.HasCardType CardType.Artifact)) Regenerability.Regenerable (Just (SlotName.MkSlotName (Text.pack "destroyed"))) Nothing Nothing)
      " {\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"regenerability\":\"Regenerable\",\"slot\":\"destroyed\"} "
  -- The other slot, and the other reading of "put into a graveyard this way":
  -- the CARDS the destruction buried rather than how many it destroyed. An
  -- independent key, so a card may write either, both or neither.
  Spec.it s "MkDestroy, a buried slot: the key is written, and independently of the count" $
    CommonSpec.assertCodec
      s
      Destroy.codec
      (Destroy.MkDestroy (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Regenerability.Regenerable Nothing (Just (SlotName.MkSlotName (Text.pack "buried"))) Nothing)
      " {\"buried\":\"buried\",\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"regenerability\":\"Regenerable\"} "
  -- The third slot, and the third reading: the PERMANENTS the sweep destroyed,
  -- which is what a rider naming each one's controller walks. Independent of the
  -- other two keys again -- this case writes it alone.
  Spec.it s "MkDestroy, a permanents slot: the key is written, and independently of the other two" $
    CommonSpec.assertCodec
      s
      Destroy.codec
      (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.HasCardType CardType.Artifact)) Regenerability.Regenerable Nothing Nothing (Just (DestroyedPermanents.Destroyed (SlotName.MkSlotName (Text.pack "swept")))))
      " {\"permanents\":{\"type\":\"Destroyed\",\"value\":\"swept\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"regenerability\":\"Regenerable\"} "
  -- Its other reading: only the permanents a graveyard received (CR 700.4).
  Spec.it s "MkDestroy, a permanents slot read as died: the reading is written" $
    CommonSpec.assertCodec
      s
      Destroy.codec
      (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Regenerability.Regenerable Nothing Nothing (Just (DestroyedPermanents.Died (SlotName.MkSlotName (Text.pack "died")))))
      " {\"permanents\":{\"type\":\"Died\",\"value\":\"died\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"regenerability\":\"Regenerable\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Destroy.codec
