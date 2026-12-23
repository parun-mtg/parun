{-# LANGUAGE Safe #-}

module Parun.Codec.GuessOverSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GuessOver as GuessOver
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GuessOver as GuessOver

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GuessOver" $ do
  Spec.it s "TheCard" $ CommonSpec.assertCodec s GuessOver.codec GuessOver.TheCard " \"TheCard\" "
  Spec.it s "AnyCard" $ CommonSpec.assertCodec s GuessOver.codec GuessOver.AnyCard " \"AnyCard\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s GuessOver.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s GuessOver.codec
