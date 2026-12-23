{-# LANGUAGE Safe #-}

module Parun.Codec.FlipOutcomeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.FlipOutcome as FlipOutcome
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FlipOutcome as FlipOutcome

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FlipOutcome" $ do
  Spec.it s "Lost" $
    CommonSpec.assertCodec
      s
      FlipOutcome.codec
      FlipOutcome.Lost
      " \"Lost\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s FlipOutcome.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s FlipOutcome.codec
