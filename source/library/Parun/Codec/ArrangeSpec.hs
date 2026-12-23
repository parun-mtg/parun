{-# LANGUAGE Safe #-}

module Parun.Codec.ArrangeSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Arrange as Arrange
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Arrange" $ do
  -- Ponder's "then put them back in any order".
  Spec.it s "MkArrange" $
    CommonSpec.assertCodec
      s
      Arrange.codec
      (Arrange.MkArrange (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "looked"))) (PlayerRef.Relative PlayerRelation.You) Nothing Nothing CardSelection.ByChoice Nothing)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"looked\"}} "
  -- Tahngarth's Glare's "that player ... puts them back in any order".
  Spec.it s "MkArrange, a named chooser" $
    CommonSpec.assertCodec
      s
      Arrange.codec
      (Arrange.MkArrange (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "looked"))) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing Nothing CardSelection.ByChoice Nothing)
      " {\"chooser\":{\"type\":\"InSlot\",\"value\":\"target\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"looked\"}} "
  -- Pools of Becoming's "put the revealed cards on the bottom of your planar
  -- deck in any order".
  Spec.it s "MkArrange, a stated end" $
    CommonSpec.assertCodec
      s
      Arrange.codec
      (Arrange.MkArrange (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "revealed"))) (PlayerRef.Relative PlayerRelation.You) (Just LibraryPosition.Bottom) Nothing CardSelection.ByChoice Nothing)
      " {\"end\":\"Bottom\",\"ref\":{\"type\":\"InSlot\",\"value\":\"revealed\"}} "
  -- Interplanar Tunnel's "put the rest of the revealed cards on the bottom in
  -- a random order", and the plane put on top bound for that "rest".
  Spec.it s "MkArrange, a bound slot and a random order" $
    CommonSpec.assertCodec
      s
      Arrange.codec
      (Arrange.MkArrange (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "revealed"))) (PlayerRef.Relative PlayerRelation.You) (Just LibraryPosition.Bottom) (Just (SlotName.MkSlotName (Text.pack "top"))) CardSelection.AtRandom Nothing)
      " {\"end\":\"Bottom\",\"ref\":{\"type\":\"InSlot\",\"value\":\"revealed\"},\"selection\":\"AtRandom\",\"slot\":\"top\"} "
  -- Lim-Dûl's Vault's "Then shuffle and put the last cards you looked at this
  -- way on top in any order".
  Spec.it s "MkArrange, a shuffle first" $
    CommonSpec.assertCodec
      s
      Arrange.codec
      (Arrange.MkArrange (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "looked"))) (PlayerRef.Relative PlayerRelation.You) (Just LibraryPosition.Top) Nothing CardSelection.ByChoice (Just (PlayerRef.Relative PlayerRelation.You)))
      " {\"end\":\"Top\",\"ref\":{\"type\":\"InSlot\",\"value\":\"looked\"},\"shuffleFirst\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Arrange.codec
