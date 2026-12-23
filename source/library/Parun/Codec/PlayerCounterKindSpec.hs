{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCounterKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerCounterKind" $ do
  Spec.it s "Energy" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Energy
      " \"Energy\" "
  Spec.it s "Ticket" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Ticket
      " \"Ticket\" "
  Spec.it s "Poison" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Poison
      " \"Poison\" "
  Spec.it s "Rad" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Rad
      " \"Rad\" "
  Spec.it s "Experience" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Experience
      " \"Experience\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlayerCounterKind.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlayerCounterKind.codec
