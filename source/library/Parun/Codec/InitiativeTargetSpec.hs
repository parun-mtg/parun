{-# LANGUAGE Safe #-}

module Parun.Codec.InitiativeTargetSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InitiativeTarget as InitiativeTarget
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.InitiativeTarget as InitiativeTarget

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InitiativeTarget" $ do
  Spec.it s "TheController" $
    CommonSpec.assertCodec
      s
      InitiativeTarget.codec
      InitiativeTarget.TheController
      " {\"type\":\"TheController\"} "
  Spec.it s "ControllerOfSource" $
    CommonSpec.assertCodec
      s
      InitiativeTarget.codec
      InitiativeTarget.ControllerOfSource
      " {\"type\":\"ControllerOfSource\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s InitiativeTarget.codec
