{-# LANGUAGE Safe #-}

module Parun.Codec.AmassKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AmassKind as AmassKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.UnlistedSubtype as UnlistedSubtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AmassKind" $ do
  Spec.it s "ArmyOf writes a color other than black" $
    CommonSpec.assertCodec
      s
      AmassKind.codec
      (AmassKind.Army (Subtype.Unlisted UnlistedSubtype.Fan) Color.Red)
      " {\"type\":\"ArmyOf\",\"value\":{\"color\":\"Red\",\"subtype\":\"Fan\"}} "
  Spec.it s "Army" $
    CommonSpec.assertCodec
      s
      AmassKind.codec
      (AmassKind.Army (Subtype.Listed ListedSubtype.Zombie) Color.Black)
      " {\"type\":\"Army\",\"value\":\"Zombie\"} "
  Spec.it s "EmpowerJace" $
    CommonSpec.assertCodec
      s
      AmassKind.codec
      AmassKind.EmpowerJace
      " {\"type\":\"EmpowerJace\"} "
