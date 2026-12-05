{-# LANGUAGE Safe #-}

module Parun.Extra.Word8Spec where

import qualified GHC.Stack as Stack
import qualified Parun.Extra.Word8 as Word8
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Extra.Word8" $ do
  Spec.describe s "toInt" $ do
    Spec.it s "works with zero" $ do
      Spec.assertEq s (Word8.toInt 0) 0

    Spec.it s "works with the largest Word8" $ do
      Spec.assertEq s (Word8.toInt 255) 255

  Spec.describe s "toWord32" $ do
    Spec.it s "works with zero" $ do
      Spec.assertEq s (Word8.toWord32 0) 0

    Spec.it s "works with the largest Word8" $ do
      Spec.assertEq s (Word8.toWord32 255) 255
