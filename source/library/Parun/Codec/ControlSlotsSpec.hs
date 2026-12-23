{-# LANGUAGE Safe #-}

module Parun.Codec.ControlSlotsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlSlots as ControlSlots
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlSlots" $ do
  -- Distinct names, so a codec swapping the two sides disagrees.
  Spec.it s "MkControlSlots" $
    CommonSpec.assertCodec
      s
      ControlSlots.codec
      (ControlSlots.MkControlSlots (SlotName.MkSlotName (Text.pack "first")) (SlotName.MkSlotName (Text.pack "second")))
      " {\"first\":\"first\",\"second\":\"second\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ControlSlots.codec
