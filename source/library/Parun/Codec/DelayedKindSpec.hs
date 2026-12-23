{-# LANGUAGE Safe #-}

module Parun.Codec.DelayedKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DelayedKind as DelayedKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DelayedKind as DelayedKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DelayedKind" $ do
  Spec.it s "OneTimeBoon" $
    CommonSpec.assertCodec
      s
      DelayedKind.codec
      DelayedKind.OneTimeBoon
      " \"OneTimeBoon\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DelayedKind.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DelayedKind.codec
