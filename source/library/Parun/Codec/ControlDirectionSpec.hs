{-# LANGUAGE Safe #-}

module Parun.Codec.ControlDirectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlDirection as ControlDirection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlDirection as ControlDirection

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlDirection" $ do
  Spec.it s "Loses" $
    CommonSpec.assertCodec
      s
      ControlDirection.codec
      ControlDirection.Loses
      " \"Loses\" "
  Spec.it s "Gains" $
    CommonSpec.assertCodec
      s
      ControlDirection.codec
      ControlDirection.Gains
      " \"Gains\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ControlDirection.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ControlDirection.codec
