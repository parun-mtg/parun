{-# LANGUAGE Safe #-}

module Parun.Codec.ToughnessSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Toughness as Toughness
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Toughness as Toughness

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Toughness" $ do
  Spec.it s "MkToughness delegates to Quantity" $
    CommonSpec.assertCodec
      s
      Toughness.codec
      (Toughness.MkToughness (Quantity.Literal 2))
      " {\"type\":\"Literal\",\"value\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Toughness.codec
