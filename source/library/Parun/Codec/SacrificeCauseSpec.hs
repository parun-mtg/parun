{-# LANGUAGE Safe #-}

module Parun.Codec.SacrificeCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SacrificeCause as SacrificeCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SacrificeCause as SacrificeCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SacrificeCause" $ do
  Spec.it s "Devour" $
    CommonSpec.assertCodec
      s
      SacrificeCause.codec
      SacrificeCause.Devour
      " \"Devour\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s SacrificeCause.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SacrificeCause.codec
