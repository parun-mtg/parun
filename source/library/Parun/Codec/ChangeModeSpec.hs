{-# LANGUAGE Safe #-}

module Parun.Codec.ChangeModeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChangeMode as ChangeMode
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChangeMode as ChangeMode

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChangeMode" $ do
  Spec.it s "Replace" $
    CommonSpec.assertCodec
      s
      ChangeMode.codec
      ChangeMode.Replace
      " \"Replace\" "
  Spec.it s "InAddition" $
    CommonSpec.assertCodec
      s
      ChangeMode.codec
      ChangeMode.InAddition
      " \"InAddition\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ChangeMode.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ChangeMode.codec
