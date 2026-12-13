{-# LANGUAGE Safe #-}

module Parun.Codec.ControlDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlDirection as ControlDirection
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlDirection as ControlDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlDirection" $ do
  Spec.it s "Loses" $
    Common.assertCodec
      s
      ControlDirection.codec
      ControlDirection.Loses
      " \"Loses\" "
  Spec.it s "Gains" $
    Common.assertCodec
      s
      ControlDirection.codec
      ControlDirection.Gains
      " \"Gains\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s ControlDirection.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s ControlDirection.codec
