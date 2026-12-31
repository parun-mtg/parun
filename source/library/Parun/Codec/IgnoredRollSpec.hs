{-# LANGUAGE Safe #-}

module Parun.Codec.IgnoredRollSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.IgnoredRoll as IgnoredRoll
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.IgnoredRoll as IgnoredRoll

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.IgnoredRoll" $ do
  Spec.it s "OnePlanar" $
    CommonSpec.assertCodec
      s
      IgnoredRoll.codec
      IgnoredRoll.OnePlanar
      " \"OnePlanar\" "
  Spec.it s "One" $
    CommonSpec.assertCodec
      s
      IgnoredRoll.codec
      IgnoredRoll.One
      " \"One\" "
  Spec.it s "OneByController" $
    CommonSpec.assertCodec
      s
      IgnoredRoll.codec
      IgnoredRoll.OneByController
      " \"OneByController\" "
