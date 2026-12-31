{-# LANGUAGE Safe #-}

module Parun.Codec.NumberClassSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NumberClass as NumberClass
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.NumberClass as NumberClass
import qualified Parun.Types.Parity as Parity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NumberClass" $ do
  Spec.it s "Prime (Zimone, All-Questioning)" $
    CommonSpec.assertCodec
      s
      NumberClass.codec
      NumberClass.Prime
      " {\"type\":\"Prime\"} "
  Spec.it s "OfParity (Chaos Moon)" $
    CommonSpec.assertCodec
      s
      NumberClass.codec
      (NumberClass.OfParity Parity.Odd)
      " {\"type\":\"OfParity\",\"value\":\"Odd\"} "
  Spec.it s "Exactly (Luck Bobblehead)" $
    CommonSpec.assertCodec
      s
      NumberClass.codec
      (NumberClass.Exactly 6)
      " {\"type\":\"Exactly\",\"value\":6} "
  Spec.it s "Square (Zimone's Homework)" $
    CommonSpec.assertCodec
      s
      NumberClass.codec
      NumberClass.Square
      " {\"type\":\"Square\"} "
  Spec.it s "Fibonacci (Zimone's Homework)" $
    CommonSpec.assertCodec
      s
      NumberClass.codec
      NumberClass.Fibonacci
      " {\"type\":\"Fibonacci\"} "
  Spec.it s "LazyCaterer (Zimone's Homework)" $
    CommonSpec.assertCodec
      s
      NumberClass.codec
      NumberClass.LazyCaterer
      " {\"type\":\"LazyCaterer\"} "
