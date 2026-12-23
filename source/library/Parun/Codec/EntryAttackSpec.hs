{-# LANGUAGE Safe #-}

module Parun.Codec.EntryAttackSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryAttack as EntryAttack
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryAttack" $ do
  Spec.it s "Chosen" $
    CommonSpec.assertCodec s EntryAttack.codec EntryAttack.Chosen " {\"type\":\"Chosen\"} "
  Spec.it s "SameAs" $
    CommonSpec.assertCodec
      s
      EntryAttack.codec
      (EntryAttack.SameAs (SlotName.MkSlotName (Text.pack "thatReturnedPermanent")))
      " {\"type\":\"SameAs\",\"value\":\"thatReturnedPermanent\"} "
  Spec.it s "UnderPlayer" $
    CommonSpec.assertCodec
      s
      EntryAttack.codec
      (EntryAttack.UnderPlayer (SlotName.MkSlotName (Text.pack "myriad opponent")))
      " {\"type\":\"UnderPlayer\",\"value\":\"myriad opponent\"} "
  Spec.it s "ThatPlayer" $
    CommonSpec.assertCodec
      s
      EntryAttack.codec
      (EntryAttack.ThatPlayer (SlotName.MkSlotName (Text.pack "thatPlayer")))
      " {\"type\":\"ThatPlayer\",\"value\":\"thatPlayer\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EntryAttack.codec
