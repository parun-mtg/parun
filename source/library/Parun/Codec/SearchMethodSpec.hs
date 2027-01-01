{-# LANGUAGE Safe #-}

module Parun.Codec.SearchMethodSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SearchMethod as SearchMethod
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SearchMethod as SearchMethod.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SearchMethod" $ do
  Spec.it s "InformationSet" $
    CommonSpec.assertCodec s SearchMethod.codec SearchMethod.Type.InformationSet " \"InformationSet\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s SearchMethod.codec
