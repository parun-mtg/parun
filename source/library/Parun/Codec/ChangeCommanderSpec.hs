{-# LANGUAGE Safe #-}

module Parun.Codec.ChangeCommanderSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChangeCommander as ChangeCommander
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChangeCommander as ChangeCommander
import qualified Parun.Types.CommanderChange as CommanderChange
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChangeCommander" $ do
  -- Year-End Review.
  Spec.it s "beside the commanders they have" $
    CommonSpec.assertCodec
      s
      ChangeCommander.codec
      (ChangeCommander.MkChangeCommander (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "chosen"))) CommanderChange.Joins)
      " {\"objects\":{\"type\":\"InSlot\",\"value\":\"chosen\"}} "
  -- You're in Command.
  Spec.it s "in place of the commanders they have" $
    CommonSpec.assertCodec
      s
      ChangeCommander.codec
      (ChangeCommander.MkChangeCommander (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) CommanderChange.Replaces)
      " {\"objects\":{\"type\":\"InSlot\",\"value\":\"target\"},\"change\":\"Replaces\"} "
