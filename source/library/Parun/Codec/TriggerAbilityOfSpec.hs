{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerAbilityOfSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Types.TriggerChoice as TriggerChoice

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TriggerAbilityOf" $ do
  let entered = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "entered"))
  Spec.it s "a chosen ability is the default" $
    CommonSpec.assertCodec
      s
      TriggerAbilityOf.codec
      (TriggerAbilityOf.MkTriggerAbilityOf entered TriggerChoice.Chosen)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"entered\"}} "
  Spec.it s "its own attack triggers" $
    CommonSpec.assertCodec
      s
      TriggerAbilityOf.codec
      (TriggerAbilityOf.MkTriggerAbilityOf entered TriggerChoice.SelfAttacks)
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"entered\"},\"which\":\"SelfAttacks\"} "
