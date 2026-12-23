{-# LANGUAGE Safe #-}

module Parun.Codec.SupertypeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Supertype" $ do
  Spec.it s "Basic" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      Supertype.Basic
      " \"Basic\" "

  Spec.it s "Legendary" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      Supertype.Legendary
      " \"Legendary\" "

  Spec.it s "Ongoing" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      Supertype.Ongoing
      " \"Ongoing\" "

  Spec.it s "Snow" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      Supertype.Snow
      " \"Snow\" "

  Spec.it s "World" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      Supertype.World
      " \"World\" "

  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Supertype.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Supertype.codec
