{-# LANGUAGE Safe #-}

module Parun.Codec.ModeListingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ModeListing as ModeListing
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ModeListing as ModeListing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ModeListing" $ do
  Spec.it s "Combined" $
    CommonSpec.assertCodec s ModeListing.codec ModeListing.Combined " \"Combined\" "
  Spec.it s "Unlisted" $
    CommonSpec.assertCodec s ModeListing.codec ModeListing.Unlisted " \"Unlisted\" "
