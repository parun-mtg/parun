{-# LANGUAGE Safe #-}

module Parun.Codec.DivisionBoundSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DivisionBound as DivisionBound
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.DivisionBound as DivisionBound

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DivisionBound" $ do
  Spec.it s "UpTo" $
    Common.assertCodec
      s
      DivisionBound.codec
      DivisionBound.UpTo
      " \"UpTo\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s DivisionBound.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s DivisionBound.codec
