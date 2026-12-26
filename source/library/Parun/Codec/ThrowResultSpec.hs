{-# LANGUAGE Safe #-}

module Parun.Codec.ThrowResultSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ThrowResult as ThrowResult
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.ThrowResult as ThrowResult

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ThrowResult" $ do
  Spec.it s "CoinCameUp" $
    CommonSpec.assertCodec
      s
      ThrowResult.codec
      (ThrowResult.CoinCameUp CoinFace.Heads)
      " {\"type\":\"CoinCameUp\",\"value\":\"Heads\"} "
  Spec.it s "DieCameUp" $
    CommonSpec.assertCodec
      s
      ThrowResult.codec
      (ThrowResult.DieCameUp 3)
      " {\"type\":\"DieCameUp\",\"value\":3} "
  Spec.it s "PlanarDieCameUp" $
    CommonSpec.assertCodec
      s
      ThrowResult.codec
      (ThrowResult.PlanarDieCameUp PlanarDieFace.Chaos)
      " {\"type\":\"PlanarDieCameUp\",\"value\":\"Chaos\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ThrowResult.codec
