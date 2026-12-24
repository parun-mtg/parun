{-# LANGUAGE Safe #-}

module Parun.Codec.CloakSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Cloak as Cloak
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Cloak" $ do
  -- Ransom Note's "cloak the top card of your library": the cards key is
  -- omitted, each instructed player cloaking from their own library.
  Spec.it s "MkCloak from the instructed player's own library omits the key" $
    CommonSpec.assertCodec
      s
      Cloak.codec
      (Cloak.MkCloak (PlayerRef.Relative PlayerRelation.You) Nothing False TapState.Untapped Nothing)
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- Expose the Culprit's "shuffle that pile, then cloak them".
  Spec.it s "MkCloak of a bound group in a random order" $
    CommonSpec.assertCodec
      s
      Cloak.codec
      (Cloak.MkCloak (PlayerRef.Relative PlayerRelation.You) (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "pile")))) True TapState.Untapped Nothing)
      " {\"cards\":{\"type\":\"InSlot\",\"value\":\"pile\"},\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"shuffled\":true} "
  -- Cryptic Coat's "cloak the top card of your library, then attach this
  -- Equipment to it".
  Spec.it s "MkCloak binding the cloaked permanent" $
    CommonSpec.assertCodec
      s
      Cloak.codec
      (Cloak.MkCloak (PlayerRef.Relative PlayerRelation.You) Nothing False TapState.Untapped (Just (SlotName.MkSlotName (Text.pack "cloaked"))))
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"slot\":\"cloaked\"} "
  -- Become Anonymous's "then cloak those cards. They enter tapped."
  Spec.it s "MkCloak of a bound group entering tapped" $
    CommonSpec.assertCodec
      s
      Cloak.codec
      (Cloak.MkCloak (PlayerRef.Relative PlayerRelation.You) (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "pile")))) True TapState.Tapped Nothing)
      " {\"cards\":{\"type\":\"InSlot\",\"value\":\"pile\"},\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"shuffled\":true,\"tapped\":\"Tapped\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Cloak.codec
