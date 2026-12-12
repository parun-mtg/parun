{-# LANGUAGE Safe #-}

module Parun.Codec.GuessOverSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GuessOver as GuessOver
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.GuessOver as GuessOver

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GuessOver" $ do
  Spec.it s "TheCard" $ Common.assertCodec s GuessOver.codec GuessOver.TheCard " \"TheCard\" "
  Spec.it s "AnyCard" $ Common.assertCodec s GuessOver.codec GuessOver.AnyCard " \"AnyCard\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s GuessOver.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s GuessOver.codec
