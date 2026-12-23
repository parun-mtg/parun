{-# LANGUAGE Safe #-}

module Parun.Codec.FaceDownReasonSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.FaceDownReason as FaceDownReason
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FaceDownReason as FaceDownReason

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FaceDownReason" $ do
  Spec.it s "Morphed" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.Morphed
      " \"Morphed\" "
  Spec.it s "Disguised" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.Disguised
      " \"Disguised\" "
  Spec.it s "Manifested" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.Manifested
      " \"Manifested\" "
  Spec.it s "Cloaked" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.Cloaked
      " \"Cloaked\" "
  Spec.it s "TurnedFaceDown" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.TurnedFaceDown
      " \"TurnedFaceDown\" "
  Spec.it s "EnteredFaceDown" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.EnteredFaceDown
      " \"EnteredFaceDown\" "
  Spec.it s "CastFaceDown" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.CastFaceDown
      " \"CastFaceDown\" "
  Spec.it s "HiddenAgenda" $
    CommonSpec.assertCodec
      s
      FaceDownReason.codec
      FaceDownReason.HiddenAgenda
      " \"HiddenAgenda\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s FaceDownReason.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s FaceDownReason.codec
