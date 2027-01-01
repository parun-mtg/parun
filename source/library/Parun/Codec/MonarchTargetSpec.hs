{-# LANGUAGE Safe #-}

module Parun.Codec.MonarchTargetSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.MonarchTarget as MonarchTarget
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MonarchTarget" $ do
  Spec.it s "TheController" $
    CommonSpec.assertCodec
      s
      MonarchTarget.codec
      MonarchTarget.TheController
      " {\"type\":\"TheController\"} "
  Spec.it s "ControllerOfSource" $
    CommonSpec.assertCodec
      s
      MonarchTarget.codec
      MonarchTarget.ControllerOfSource
      " {\"type\":\"ControllerOfSource\"} "
  Spec.it s "InSlot" $
    CommonSpec.assertCodec
      s
      MonarchTarget.codec
      (MonarchTarget.InSlot (SlotName.MkSlotName (Text.pack "player")))
      " {\"type\":\"InSlot\",\"value\":\"player\"} "
  Spec.it s "Nobody" $
    CommonSpec.assertCodec
      s
      MonarchTarget.codec
      MonarchTarget.Nobody
      " {\"type\":\"Nobody\"} "
