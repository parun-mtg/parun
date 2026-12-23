{-# LANGUAGE Safe #-}

module Parun.Codec.ZoneSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Zone" $ do
  Spec.it s "Library" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Library
      " \"Library\" "
  Spec.it s "Hand" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Hand
      " \"Hand\" "
  Spec.it s "Graveyard" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Graveyard
      " \"Graveyard\" "
  Spec.it s "Battlefield" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Battlefield
      " \"Battlefield\" "
  Spec.it s "Stack" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Stack
      " \"Stack\" "
  Spec.it s "Exile" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Exile
      " \"Exile\" "
  Spec.it s "Ante" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Ante
      " \"Ante\" "
  Spec.it s "Command" $
    CommonSpec.assertCodec
      s
      Zone.codec
      Zone.Command
      " \"Command\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Zone.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Zone.codec
