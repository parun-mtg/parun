{-# LANGUAGE Safe #-}

module Parun.Codec.ChooserSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Chooser as Chooser
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Chooser" $ do
  Spec.it s "TheController" $
    CommonSpec.assertCodec
      s
      Chooser.codec
      Chooser.TheController
      " {\"type\":\"TheController\"} "
  Spec.it s "EachInScope" $
    CommonSpec.assertCodec
      s
      Chooser.codec
      Chooser.EachInScope
      " {\"type\":\"EachInScope\"} "
  Spec.it s "TheControllerInEach" $
    CommonSpec.assertCodec
      s
      Chooser.codec
      Chooser.TheControllerInEach
      " {\"type\":\"TheControllerInEach\"} "
  Spec.it s "BoundInSlot" $
    CommonSpec.assertCodec
      s
      Chooser.codec
      (Chooser.BoundInSlot (SlotName.MkSlotName (Text.pack "opponent")))
      " {\"type\":\"BoundInSlot\",\"value\":\"opponent\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Chooser.codec
