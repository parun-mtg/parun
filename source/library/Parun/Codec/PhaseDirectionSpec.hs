{-# LANGUAGE Safe #-}

module Parun.Codec.PhaseDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PhaseDirection as PhaseDirection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PhaseDirection as PhaseDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PhaseDirection" $ do
  Spec.it s "In" $
    CommonSpec.assertCodec
      s
      PhaseDirection.codec
      PhaseDirection.In
      " \"In\" "
  Spec.it s "Out" $
    CommonSpec.assertCodec
      s
      PhaseDirection.codec
      PhaseDirection.Out
      " \"Out\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PhaseDirection.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PhaseDirection.codec
