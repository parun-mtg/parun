{-# LANGUAGE Safe #-}

module Parun.Codec.OptionalDecisionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OptionalDecision as OptionalDecision
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.OptionalDecision as OptionalDecision.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OptionalDecision" $ do
  Spec.it s "Exercises" $
    CommonSpec.assertCodec s OptionalDecision.codec OptionalDecision.Type.Exercises " \"Exercises\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s OptionalDecision.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s OptionalDecision.codec
