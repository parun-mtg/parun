{-# LANGUAGE Safe #-}

module Parun.Codec.HiddenZoneSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.HiddenZone as HiddenZone
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.HiddenZone as HiddenZone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HiddenZone" $ do
  Spec.it s "Hand" $
    CommonSpec.assertCodec
      s
      HiddenZone.codec
      HiddenZone.Hand
      " \"Hand\" "
  Spec.it s "Library" $
    CommonSpec.assertCodec
      s
      HiddenZone.codec
      HiddenZone.Library
      " \"Library\" "
