{-# LANGUAGE Safe #-}

module Parun.Codec.RegenerabilitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Regenerability as Regenerability
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Regenerability as Regenerability

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Regenerability" $ do
  Spec.it s "Regenerable" $
    CommonSpec.assertCodec
      s
      Regenerability.codec
      Regenerability.Regenerable
      " \"Regenerable\" "
  Spec.it s "CantBeRegenerated" $
    CommonSpec.assertCodec
      s
      Regenerability.codec
      Regenerability.CantBeRegenerated
      " \"CantBeRegenerated\" "
