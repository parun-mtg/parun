{-# LANGUAGE Safe #-}

module Parun.Codec.JoinedAttackSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.JoinedAttack as JoinedAttack
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.JoinedAttack" $ do
  Spec.it s "Alongside" $
    Common.assertCodec
      s
      JoinedAttack.codec
      (JoinedAttack.Alongside (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatAttackingPlayer"))))
      " {\"type\":\"Alongside\",\"value\":{\"type\":\"InSlot\",\"value\":\"thatAttackingPlayer\"}} "
  Spec.it s "ThatPlayer" $
    Common.assertCodec
      s
      JoinedAttack.codec
      (JoinedAttack.ThatPlayer (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "defender"))))
      " {\"type\":\"ThatPlayer\",\"value\":{\"type\":\"InSlot\",\"value\":\"defender\"}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s JoinedAttack.codec
