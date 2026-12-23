{-# LANGUAGE Safe #-}

module Parun.Codec.RevealCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RevealCause as RevealCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DrawnUnder as DrawnUnder
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealTiming as RevealTiming

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RevealCause" $ do
  Spec.it s "Ordinary" $
    CommonSpec.assertCodec
      s
      RevealCause.codec
      RevealCause.Ordinary
      " {\"type\":\"Ordinary\"} "
  Spec.it s "ForMiracle" $
    CommonSpec.assertCodec
      s
      RevealCause.codec
      (RevealCause.ForMiracle (KeywordCost.ManaCostReducedBy (ManaCost.MkManaCost [])))
      " {\"type\":\"ForMiracle\",\"value\":{\"type\":\"ManaCostReducedBy\",\"value\":[]}} "
  Spec.it s "AsDrawnUnder" $
    CommonSpec.assertCodec
      s
      RevealCause.codec
      (RevealCause.AsDrawnUnder (DrawnUnder.MkDrawnUnder (ObjectId.MkObjectId 7) RevealTiming.AsDrawn))
      " {\"type\":\"AsDrawnUnder\",\"value\":{\"under\":7,\"timing\":\"AsDrawn\"}} "
  Spec.it s "LeavingFaceDown" $
    CommonSpec.assertCodec
      s
      RevealCause.codec
      RevealCause.LeavingFaceDown
      " {\"type\":\"LeavingFaceDown\"} "
  Spec.it s "LeavingFaceDownComponent" $
    CommonSpec.assertCodec
      s
      RevealCause.codec
      RevealCause.LeavingFaceDownComponent
      " {\"type\":\"LeavingFaceDownComponent\"} "
  Spec.it s "FaceDownSpell" $
    CommonSpec.assertCodec
      s
      RevealCause.codec
      RevealCause.FaceDownSpell
      " {\"type\":\"FaceDownSpell\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RevealCause.codec
