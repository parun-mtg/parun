{-# LANGUAGE Safe #-}

module Parun.Codec.FlipStopSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FlipStop as FlipStop
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FlipStop" $ do
  Spec.it s "AtLoss" $
    Common.assertCodec s FlipStop.codec FlipStop.AtLoss " {\"type\":\"AtLoss\"} "
  Spec.it s "AtLossOrChoice" $
    Common.assertCodec s FlipStop.codec FlipStop.AtLossOrChoice " {\"type\":\"AtLossOrChoice\"} "
  Spec.it s "AtLossOrCount" $
    Common.assertCodec s FlipStop.codec (FlipStop.AtLossOrCount (Quantity.InSlot (SlotName.MkSlotName (Text.pack "n")))) " {\"type\":\"AtLossOrCount\",\"value\":{\"type\":\"InSlot\",\"value\":\"n\"}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s FlipStop.codec
