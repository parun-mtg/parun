{-# LANGUAGE Safe #-}

module Parun.Codec.LetterPlaceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LetterPlace as LetterPlace
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LetterPlace as LetterPlace

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LetterPlace" $ do
  Spec.it s "InFirstWord" $
    CommonSpec.assertCodec
      s
      LetterPlace.codec
      LetterPlace.InFirstWord
      " \"InFirstWord\" "
