{-# LANGUAGE Safe #-}

module Parun.Codec.BecomesBlockedSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BecomesBlocked as BecomesBlocked
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BecomesBlocked as BecomesBlocked
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BecomesBlocked" $ do
  Spec.it s "omits a blocker nobody names" $
    CommonSpec.assertCodec
      s
      BecomesBlocked.codec
      (BecomesBlocked.MkBecomesBlocked (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing)
      " {\"attackers\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "carries the blocker" $
    CommonSpec.assertCodec
      s
      BecomesBlocked.codec
      (BecomesBlocked.MkBecomesBlocked (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "attacker"))) (Just (SlotName.MkSlotName (Text.pack "self"))))
      " {\"attackers\":{\"type\":\"InSlot\",\"value\":\"attacker\"},\"by\":\"self\"} "
