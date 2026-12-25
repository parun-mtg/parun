{-# LANGUAGE Safe #-}

module Parun.Codec.CopyPowerToughnessSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyPowerToughness as CopyPowerToughness
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetPowerToughness as SetPowerToughness

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyPowerToughness" $ do
  Spec.it s "Numbers round-trips" $
    CommonSpec.assertCodec
      s
      (CopyPowerToughness.codec Common.integer)
      (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness {SetPowerToughness.power = 7, SetPowerToughness.toughness = 8}))
      " {\"type\":\"Numbers\",\"value\":{\"power\":7,\"toughness\":8}} "
  Spec.it s "Defined round-trips" $
    CommonSpec.assertCodec
      s
      (CopyPowerToughness.codec Common.integer)
      (CopyPowerToughness.Defined (CharacteristicPT.MkCharacteristicPT {CharacteristicPT.power = Quantity.Literal 1, CharacteristicPT.toughness = Quantity.Literal 2}))
      " {\"type\":\"Defined\",\"value\":{\"power\":{\"type\":\"Literal\",\"value\":1},\"toughness\":{\"type\":\"Literal\",\"value\":2}}} "
  Spec.it s "Own round-trips" $
    CommonSpec.assertCodec
      s
      (CopyPowerToughness.codec Common.integer)
      CopyPowerToughness.Own
      " {\"type\":\"Own\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (CopyPowerToughness.codec Common.integer)
