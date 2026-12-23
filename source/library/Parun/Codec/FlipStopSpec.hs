{-# LANGUAGE Safe #-}

module Parun.Codec.FlipStopSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FlipStop as FlipStop
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FlipStop" $ do
  Spec.it s "AtLoss" $
    CommonSpec.assertCodec s FlipStop.codec FlipStop.AtLoss " {\"type\":\"AtLoss\"} "
  Spec.it s "AtLossOrChoice" $
    CommonSpec.assertCodec s FlipStop.codec FlipStop.AtLossOrChoice " {\"type\":\"AtLossOrChoice\"} "
  Spec.it s "AtLossOrCount" $
    CommonSpec.assertCodec s FlipStop.codec (FlipStop.AtLossOrCount (Quantity.InSlot (SlotName.MkSlotName (Text.pack "n")))) " {\"type\":\"AtLossOrCount\",\"value\":{\"type\":\"InSlot\",\"value\":\"n\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s FlipStop.codec
