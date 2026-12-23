{-# LANGUAGE Safe #-}

module Parun.Codec.JoinAttackSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.JoinAttack as JoinAttack
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.JoinAttack" $ do
  Spec.it s "round-trips" $
    CommonSpec.assertCodec
      s
      JoinAttack.codec
      (JoinAttack.MkJoinAttack (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (JoinedAttack.Alongside (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatAttackingPlayer")))))
      " {\"attacked\":{\"type\":\"Alongside\",\"value\":{\"type\":\"InSlot\",\"value\":\"thatAttackingPlayer\"}},\"creature\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s JoinAttack.codec
