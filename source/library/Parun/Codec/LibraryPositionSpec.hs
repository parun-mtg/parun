{-# LANGUAGE Safe #-}

module Parun.Codec.LibraryPositionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LibraryPosition as LibraryPosition
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LibraryPosition as LibraryPosition

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LibraryPosition" $ do
  Spec.it s "Top" $
    CommonSpec.assertCodec
      s
      LibraryPosition.codec
      LibraryPosition.Top
      " \"Top\" "
  Spec.it s "Bottom" $
    CommonSpec.assertCodec
      s
      LibraryPosition.codec
      LibraryPosition.Bottom
      " \"Bottom\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s LibraryPosition.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s LibraryPosition.codec
