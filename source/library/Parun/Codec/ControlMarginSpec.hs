{-# LANGUAGE Safe #-}

module Parun.Codec.ControlMarginSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlMargin as ControlMargin
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlMargin as ControlMargin

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlMargin" $ do
  Spec.it s "AtLeast" $
    CommonSpec.assertCodec s ControlMargin.codec (ControlMargin.AtLeast 1) " {\"type\":\"AtLeast\",\"value\":1} "
  Spec.it s "MoreThanYou" $
    CommonSpec.assertCodec s ControlMargin.codec (ControlMargin.MoreThanYou 2) " {\"type\":\"MoreThanYou\",\"value\":2} "
  Spec.it s "MoreThanEachOther" $
    CommonSpec.assertCodec s ControlMargin.codec (ControlMargin.MoreThanEachOther 1) " {\"type\":\"MoreThanEachOther\",\"value\":1} "
  Spec.it s "FewerThanYou" $
    CommonSpec.assertCodec s ControlMargin.codec (ControlMargin.FewerThanYou 2) " {\"type\":\"FewerThanYou\",\"value\":2} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ControlMargin.codec
