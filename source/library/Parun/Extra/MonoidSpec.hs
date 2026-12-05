{-# LANGUAGE Safe #-}

module Parun.Extra.MonoidSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Extra.Monoid as Monoid
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Extra.Monoid" $ do
  Spec.describe s "sepBy" $ do
    Spec.it s "works with an empty list" $ do
      Spec.assertEq s (Monoid.sepBy "," []) ""

    Spec.it s "works with one element" $ do
      Spec.assertEq s (Monoid.sepBy "," ["a"]) "a"

    Spec.it s "works with two elements" $ do
      Spec.assertEq s (Monoid.sepBy "," ["a", "b"]) "a,b"
