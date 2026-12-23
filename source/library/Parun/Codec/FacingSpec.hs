{-# LANGUAGE Safe #-}

module Parun.Codec.FacingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Facing as Facing
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Facing" $ do
  Spec.it s "FaceUp" $
    CommonSpec.assertCodec s Facing.codec Facing.FaceUp " {\"type\":\"FaceUp\"} "
  -- Through Facing.faceDown, the constructor every producer that lists nothing
  -- uses, so the arm is exercised the way the engine writes it.
  Spec.it s "FaceDown" $
    CommonSpec.assertCodec
      s
      Facing.codec
      (Facing.faceDown FaceDownReason.Manifested)
      " {\"type\":\"FaceDown\",\"value\":{\"reason\":\"Manifested\",\"listed\":{}}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Facing.codec
