{-# LANGUAGE Safe #-}

module Parun.Codec.SetPowerToughnessSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SetPowerToughness as SetPowerToughness
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SetPowerToughness as SetPowerToughness

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SetPowerToughness" $ do
  -- CR 707.9b. The fixture is deliberately NOT square: Quicksilver Gargantuan's
  -- own 7/7 would round-trip a codec that swapped the two boxes.
  Spec.it s "MkSetPowerToughness, an asymmetric body" $
    CommonSpec.assertCodec
      s
      (SetPowerToughness.codec Common.integer)
      (SetPowerToughness.MkSetPowerToughness {SetPowerToughness.power = 3, SetPowerToughness.toughness = 4})
      " {\"power\":3,\"toughness\":4} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (SetPowerToughness.codec Common.integer)
