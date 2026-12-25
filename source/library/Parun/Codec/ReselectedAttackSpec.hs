{-# LANGUAGE Safe #-}

module Parun.Codec.ReselectedAttackSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ReselectedAttack as ReselectedAttack
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.ReselectedAttack as ReselectedAttack
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReselectedAttack" $ do
  Spec.it s "Among" $
    CommonSpec.assertCodec
      s
      ReselectedAttack.codec
      (ReselectedAttack.Among (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfBattle]))
      " {\"type\":\"Among\",\"value\":[\"OfPlayer\",\"OfBattle\"]} "
  Spec.it s "ThatPlayer" $
    CommonSpec.assertCodec
      s
      ReselectedAttack.codec
      (ReselectedAttack.ThatPlayer (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player"))))
      " {\"type\":\"ThatPlayer\",\"value\":{\"type\":\"InSlot\",\"value\":\"player\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ReselectedAttack.codec
