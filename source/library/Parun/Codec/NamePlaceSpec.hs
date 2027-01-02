{-# LANGUAGE Safe #-}

module Parun.Codec.NamePlaceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NamePlace as NamePlace
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NamePlace as NamePlace

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NamePlace" $ do
  Spec.it s "FirstWord" $
    CommonSpec.assertCodec
      s
      NamePlace.codec
      NamePlace.FirstWord
      " \"FirstWord\" "
