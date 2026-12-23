{-# LANGUAGE Safe #-}

module Parun.Codec.AmassKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AmassKind as AmassKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AmassKind" $ do
  Spec.it s "Army" $
    CommonSpec.assertCodec
      s
      AmassKind.codec
      (AmassKind.Army Subtype.Zombie)
      " {\"type\":\"Army\",\"value\":\"Zombie\"} "
  Spec.it s "EmpowerJace" $
    CommonSpec.assertCodec
      s
      AmassKind.codec
      AmassKind.EmpowerJace
      " {\"type\":\"EmpowerJace\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s AmassKind.codec
