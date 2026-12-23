{-# LANGUAGE Safe #-}

module Parun.Codec.RequiredBlockersSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RequiredBlockers as RequiredBlockers
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RequiredBlockers as RequiredBlockers

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RequiredBlockers" $ do
  Spec.it s "ExactlyOne" $
    CommonSpec.assertCodec
      s
      RequiredBlockers.codec
      RequiredBlockers.ExactlyOne
      " \"ExactlyOne\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RequiredBlockers.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RequiredBlockers.codec
