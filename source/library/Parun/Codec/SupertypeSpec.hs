{-# LANGUAGE Safe #-}

module Parun.Codec.SupertypeSpec where

import qualified Data.List as List
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.UnlistedSupertype as UnlistedSupertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Supertype" $ do
  Spec.it s "Basic" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Listed ListedSupertype.Basic)
      " \"Basic\" "

  Spec.it s "Continuous" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Unlisted UnlistedSupertype.Continuous)
      " \"Continuous\" "

  Spec.it s "Host" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Unlisted UnlistedSupertype.Host)
      " \"Host\" "

  Spec.it s "Legendary" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Listed ListedSupertype.Legendary)
      " \"Legendary\" "

  Spec.it s "Mono" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Unlisted UnlistedSupertype.Mono)
      " \"Mono\" "

  Spec.it s "Ongoing" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Listed ListedSupertype.Ongoing)
      " \"Ongoing\" "

  Spec.it s "Poly" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Unlisted UnlistedSupertype.Poly)
      " \"Poly\" "

  Spec.it s "Snow" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Listed ListedSupertype.Snow)
      " \"Snow\" "

  Spec.it s "World" $
    CommonSpec.assertCodec
      s
      Supertype.codec
      (Supertype.Listed ListedSupertype.World)
      " \"World\" "
  -- The wire writes a listed name and an unlisted one alike.
  Spec.it s "no name is in both enums" $ do
    let names = fmap Supertype.name Supertype.every
    Spec.assertEqWith s "repeated names" (names List.\\ Set.toList (Set.fromList names)) []
