{-# LANGUAGE Safe #-}

module Parun.Codec.MeasuresSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Measures as Measures
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Measures" $ do
  -- Two different measures, so a codec reading the operand's measure as the
  -- candidate's goes red.
  Spec.it s "MkMeasures" $
    CommonSpec.assertCodec
      s
      Measures.codec
      (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.OfSource Measure.Toughness))
      " {\"measure\":\"Power\",\"comparison\":\"AtLeast\",\"operand\":{\"type\":\"OfSource\",\"value\":\"Toughness\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Measures.codec
