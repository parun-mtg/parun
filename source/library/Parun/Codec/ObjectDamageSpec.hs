{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectDamageSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectDamage as ObjectDamage
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageExtent as DamageExtent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ObjectDamage as ObjectDamage.Type
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ObjectDamage" $ do
  Spec.it s "any source omits the filter" $
    CommonSpec.assertCodec
      s
      ObjectDamage.codec
      (ObjectDamage.Type.MkObjectDamage {ObjectDamage.Type.direction = DamageDirection.DealtTo, ObjectDamage.Type.by = Nothing, ObjectDamage.Type.kind = Nothing, ObjectDamage.Type.to = Nothing, ObjectDamage.Type.extent = DamageExtent.Overall, ObjectDamage.Type.excess = False})
      " {\"direction\":\"DealtTo\"} "
  Spec.it s "sources matching a filter" $
    CommonSpec.assertCodec
      s
      ObjectDamage.codec
      (ObjectDamage.Type.MkObjectDamage {ObjectDamage.Type.direction = DamageDirection.DealtTo, ObjectDamage.Type.by = Just (Filter.HeldByRecipient Holder.Controller), ObjectDamage.Type.kind = Nothing, ObjectDamage.Type.to = Nothing, ObjectDamage.Type.extent = DamageExtent.Overall, ObjectDamage.Type.excess = False})
      " {\"direction\":\"DealtTo\",\"by\":{\"type\":\"HeldByRecipient\",\"value\":\"Controller\"}} "
  Spec.it s "noncombat damage alone" $
    CommonSpec.assertCodec
      s
      ObjectDamage.codec
      (ObjectDamage.Type.MkObjectDamage {ObjectDamage.Type.direction = DamageDirection.DealtBy, ObjectDamage.Type.by = Nothing, ObjectDamage.Type.kind = Just DamageKind.Noncombat, ObjectDamage.Type.to = Nothing, ObjectDamage.Type.extent = DamageExtent.Overall, ObjectDamage.Type.excess = False})
      " {\"direction\":\"DealtBy\",\"kind\":\"Noncombat\"} "
  Spec.it s "damage dealt to the players named" $
    CommonSpec.assertCodec
      s
      ObjectDamage.codec
      (ObjectDamage.Type.MkObjectDamage {ObjectDamage.Type.direction = DamageDirection.DealtBy, ObjectDamage.Type.by = Nothing, ObjectDamage.Type.kind = Nothing, ObjectDamage.Type.to = Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))), ObjectDamage.Type.extent = DamageExtent.Overall, ObjectDamage.Type.excess = False})
      " {\"direction\":\"DealtBy\",\"to\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}} "
  Spec.it s "the most dealt to any one recipient" $
    CommonSpec.assertCodec
      s
      ObjectDamage.codec
      (ObjectDamage.Type.MkObjectDamage {ObjectDamage.Type.direction = DamageDirection.DealtBy, ObjectDamage.Type.by = Nothing, ObjectDamage.Type.kind = Nothing, ObjectDamage.Type.to = Nothing, ObjectDamage.Type.extent = DamageExtent.GreatestPair, ObjectDamage.Type.excess = False})
      " {\"direction\":\"DealtBy\",\"extent\":\"GreatestPair\"} "
  Spec.it s "excess damage alone" $
    CommonSpec.assertCodec
      s
      ObjectDamage.codec
      (ObjectDamage.Type.MkObjectDamage {ObjectDamage.Type.direction = DamageDirection.DealtTo, ObjectDamage.Type.by = Nothing, ObjectDamage.Type.kind = Nothing, ObjectDamage.Type.to = Nothing, ObjectDamage.Type.extent = DamageExtent.Overall, ObjectDamage.Type.excess = True})
      " {\"direction\":\"DealtTo\",\"excess\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ObjectDamage.codec
