{-# LANGUAGE Safe #-}

module Parun.Codec.PromoteToCommanderSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PromoteToCommander as PromoteToCommander
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PromoteToCommander as PromoteToCommander
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PromoteToCommander" $ do
  -- Year-End Review.
  Spec.it s "beside the commanders they have" $
    CommonSpec.assertCodec
      s
      PromoteToCommander.codec
      (PromoteToCommander.MkPromoteToCommander (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "chosen"))) False)
      " {\"objects\":{\"type\":\"InSlot\",\"value\":\"chosen\"}} "
  -- You're in Command.
  Spec.it s "in place of the commanders they have" $
    CommonSpec.assertCodec
      s
      PromoteToCommander.codec
      (PromoteToCommander.MkPromoteToCommander (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) True)
      " {\"objects\":{\"type\":\"InSlot\",\"value\":\"target\"},\"only\":true} "
