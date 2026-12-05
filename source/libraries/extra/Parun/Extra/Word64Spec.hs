{-# LANGUAGE Safe #-}

module Parun.Extra.Word64Spec where

import qualified GHC.Stack as Stack
import qualified Parun.Extra.Word64 as Word64
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Extra.Word64" $ do
  Spec.describe s "toNatural" $ do
    Spec.it s "works with zero" $ do
      Spec.assertEq s (Word64.toNatural 0) 0

    Spec.it s "works with the largest Word64" $ do
      Spec.assertEq s (Word64.toNatural 18446744073709551615) 18446744073709551615

  Spec.describe s "toWord32s" $ do
    Spec.it s "puts the low half first" $ do
      Spec.assertEq s (Word64.toWord32s 0x0123456789abcdef) (0x89abcdef, 0x01234567)

    Spec.it s "works with the largest Word64" $ do
      Spec.assertEq s (Word64.toWord32s 18446744073709551615) (4294967295, 4294967295)

  Spec.describe s "mix" $ do
    Spec.it s "matches SplitMix64's first output from seed zero" $ do
      Spec.assertEq s (Word64.mix 0x9e3779b97f4a7c15) 0xe220a8397b1dcdaf

  Spec.describe s "combine" $ do
    Spec.it s "depends on the order of its words" $ do
      Spec.assertEq s (Word64.combine (Word64.combine 0 1) 2 == Word64.combine (Word64.combine 0 2) 1) False
