{-# LANGUAGE Safe #-}

module Parun.Codec.UntapScopeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.UntapScope as UntapScope
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.UntapScope as UntapScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.UntapScope" $ do
  Spec.it s "AnyUntap" $
    CommonSpec.assertCodec
      s
      UntapScope.codec
      UntapScope.AnyUntap
      " \"AnyUntap\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s UntapScope.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s UntapScope.codec
