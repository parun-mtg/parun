{-# LANGUAGE Safe #-}

module Parun.EntropySpec where

import qualified Data.ByteString as ByteString
import qualified GHC.Stack as Stack
import qualified Parun.Entropy as Entropy
import qualified Parun.Entropy.Draw as Draw
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s = Spec.describe s "Parun.Entropy" $ do
  Spec.describe s "seed" $ do
    Spec.it s "draws 32 bytes, different each time" $ do
      one <- Entropy.seed
      two <- Entropy.seed
      Spec.assertEq s (ByteString.length one) 32
      Spec.assertEq s (ByteString.length two) 32
      Spec.assertBool s (one /= two) "differ"

  Spec.describe s "draw" $ do
    Spec.it s "draws as many bytes as asked" $ do
      bytes <- Draw.draw 7
      Spec.assertEq s (ByteString.length bytes) 7
