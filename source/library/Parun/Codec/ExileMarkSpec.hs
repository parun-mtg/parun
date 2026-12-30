{-# LANGUAGE Safe #-}

module Parun.Codec.ExileMarkSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExileMark as ExileMark
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExileMark as ExileMark

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExileMark" $ do
  Spec.it s "Foretold" $
    CommonSpec.assertCodec
      s
      ExileMark.codec
      ExileMark.Foretold
      " \"Foretold\" "
