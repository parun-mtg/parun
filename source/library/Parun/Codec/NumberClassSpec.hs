{-# LANGUAGE Safe #-}

module Parun.Codec.NumberClassSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NumberClass as NumberClass
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.NumberClass as NumberClass
import qualified Parun.Types.Parity as Parity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NumberClass" $ do
  Spec.it s "Prime (Zimone, All-Questioning)" $
    Common.assertCodec
      s
      NumberClass.codec
      NumberClass.Prime
      " {\"type\":\"Prime\"} "
  Spec.it s "OfParity (Chaos Moon)" $
    Common.assertCodec
      s
      NumberClass.codec
      (NumberClass.OfParity Parity.Odd)
      " {\"type\":\"OfParity\",\"value\":\"Odd\"} "
  Spec.it s "Exactly (Luck Bobblehead)" $
    Common.assertCodec
      s
      NumberClass.codec
      (NumberClass.Exactly 6)
      " {\"type\":\"Exactly\",\"value\":6} "
  Spec.it s "has a schema" $ Common.assertHasSchema s NumberClass.codec
