{-# LANGUAGE Safe #-}

module Parun.Codec.DrawPlaceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DrawPlace as DrawPlace
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DrawPlace as DrawPlace.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DrawPlace" $ do
  Spec.it s "Anywhere" $
    CommonSpec.assertCodec s DrawPlace.codec DrawPlace.Type.Anywhere " \"Anywhere\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s DrawPlace.codec
