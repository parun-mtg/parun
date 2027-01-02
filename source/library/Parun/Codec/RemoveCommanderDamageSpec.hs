{-# LANGUAGE Safe #-}

module Parun.Codec.RemoveCommanderDamageSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s =
  -- Soul Drainer.
  Spec.describe s "Parun.Codec.RemoveCommanderDamage"
    . Spec.it s "a target's damage to its controller"
    $ CommonSpec.assertCodec
      s
      RemoveCommanderDamage.codec
      (RemoveCommanderDamage.MkRemoveCommanderDamage (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (PlayerRef.Relative PlayerRelation.You))
      " {\"commanders\":{\"type\":\"InSlot\",\"value\":\"target\"},\"from\":{\"type\":\"Relative\",\"value\":\"You\"}} "
