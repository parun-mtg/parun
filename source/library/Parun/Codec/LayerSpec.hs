{-# LANGUAGE Safe #-}

module Parun.Codec.LayerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Layer as Layer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Layer as Layer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Layer" $ do
  Spec.it s "ModifyPT" $
    CommonSpec.assertCodec
      s
      Layer.codec
      Layer.ModifyPT
      " \"ModifyPT\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Layer.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Layer.codec
