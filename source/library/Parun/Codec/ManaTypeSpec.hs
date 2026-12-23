{-# LANGUAGE Safe #-}

module Parun.Codec.ManaTypeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ManaType as ManaType

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaType" $ do
  Spec.it s "Colored" $
    CommonSpec.assertCodec
      s
      ManaType.codec
      (ManaType.Colored Color.Red)
      " {\"type\":\"Colored\",\"value\":\"Red\"} "
  Spec.it s "Colorless" $
    CommonSpec.assertCodec
      s
      ManaType.codec
      ManaType.Colorless
      " {\"type\":\"Colorless\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ManaType.codec
