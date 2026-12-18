{-# LANGUAGE Safe #-}

module Parun.Codec.PhaseDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PhaseDirection as PhaseDirection
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.PhaseDirection as PhaseDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PhaseDirection" $ do
  Spec.it s "In" $
    Common.assertCodec
      s
      PhaseDirection.codec
      PhaseDirection.In
      " \"In\" "
  Spec.it s "Out" $
    Common.assertCodec
      s
      PhaseDirection.codec
      PhaseDirection.Out
      " \"Out\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s PhaseDirection.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s PhaseDirection.codec
