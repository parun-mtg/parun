{-# LANGUAGE Safe #-}

module Parun.Codec.CastWindowSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastWindow as CastWindow
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastWindow as CastWindow

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastWindow" $ do
  Spec.it s "ThisTurn" $
    CommonSpec.assertCodec
      s
      CastWindow.codec
      CastWindow.ThisTurn
      " \"ThisTurn\" "
  Spec.it s "ThisGame" $
    CommonSpec.assertCodec
      s
      CastWindow.codec
      CastWindow.ThisGame
      " \"ThisGame\" "
  Spec.it s "SinceYourLastTurnBegan" $
    CommonSpec.assertCodec
      s
      CastWindow.codec
      CastWindow.SinceYourLastTurnBegan
      " \"SinceYourLastTurnBegan\" "
  Spec.it s "BeforeEvaluated" $
    CommonSpec.assertCodec
      s
      CastWindow.codec
      CastWindow.BeforeEvaluated
      " \"BeforeEvaluated\" "
  Spec.it s "OtherThanEvaluated" $
    CommonSpec.assertCodec
      s
      CastWindow.codec
      CastWindow.OtherThanEvaluated
      " \"OtherThanEvaluated\" "
