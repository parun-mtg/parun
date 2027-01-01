{-# LANGUAGE Safe #-}

module Parun.Codec.HeldShareSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.HeldShare as HeldShare
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.HeldShare as HeldShare

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HeldShare" $ do
  Spec.it s "Some" $ CommonSpec.assertCodec s HeldShare.codec HeldShare.Some " \"Some\" "
  Spec.it s "MostCommon" $ CommonSpec.assertCodec s HeldShare.codec HeldShare.MostCommon " \"MostCommon\" "
  Spec.it s "None" $ CommonSpec.assertCodec s HeldShare.codec HeldShare.None " \"None\" "
