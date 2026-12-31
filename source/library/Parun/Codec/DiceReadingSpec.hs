{-# LANGUAGE Safe #-}

module Parun.Codec.DiceReadingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DiceReading as DiceReading
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.NumberClass as NumberClass
import qualified Parun.Types.Parity as Parity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DiceReading" $ do
  Spec.it s "ChooseOne" $
    CommonSpec.assertCodec
      s
      DiceReading.codec
      DiceReading.ChooseOne
      " {\"type\":\"ChooseOne\"} "
  Spec.it s "Total" $
    CommonSpec.assertCodec
      s
      DiceReading.codec
      DiceReading.Total
      " {\"type\":\"Total\"} "
  Spec.it s "Both" $
    CommonSpec.assertCodec
      s
      DiceReading.codec
      DiceReading.Both
      " {\"type\":\"Both\"} "
  Spec.it s "Different" $
    CommonSpec.assertCodec
      s
      DiceReading.codec
      DiceReading.Different
      " {\"type\":\"Different\"} "
  Spec.it s "Matching one class" $
    CommonSpec.assertCodec
      s
      DiceReading.codec
      (DiceReading.Matching (NumberClass.Exactly 6) Nothing)
      " {\"type\":\"Matching\",\"value\":{\"slot\":{\"type\":\"Exactly\",\"value\":6}}} "
  Spec.it s "Matching two classes (Luck Bobblehead)" $
    CommonSpec.assertCodec
      s
      DiceReading.codec
      (DiceReading.Matching (NumberClass.OfParity Parity.Even) (Just (NumberClass.Exactly 6)))
      " {\"type\":\"Matching\",\"value\":{\"other\":{\"type\":\"Exactly\",\"value\":6},\"slot\":{\"type\":\"OfParity\",\"value\":\"Even\"}}} "
