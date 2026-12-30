{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermanentAction as PermanentAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PermanentAction as PermanentAction

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermanentAction" $ do
  Spec.it s "Evolve" $
    CommonSpec.assertCodec
      s
      PermanentAction.codec
      PermanentAction.Evolve
      " \"Evolve\" "
