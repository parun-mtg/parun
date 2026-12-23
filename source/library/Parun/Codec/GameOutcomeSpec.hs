{-# LANGUAGE Safe #-}

module Parun.Codec.GameOutcomeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GameOutcome as GameOutcome
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GameOutcome as GameOutcome

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GameOutcome" $ do
  Spec.it s "Win" $
    CommonSpec.assertCodec
      s
      GameOutcome.codec
      GameOutcome.Win
      " \"Win\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s GameOutcome.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s GameOutcome.codec
