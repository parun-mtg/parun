{-# LANGUAGE Safe #-}

module Parun.Codec.ChoiceReadingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoiceReading as ChoiceReading
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChoiceReading" $ do
  Spec.it s "At First" $
    CommonSpec.assertCodec
      s
      ChoiceReading.codec
      (ChoiceReading.At ChoiceOrdinal.First)
      " \"First\" "
  Spec.it s "At Third" $
    CommonSpec.assertCodec
      s
      ChoiceReading.codec
      (ChoiceReading.At ChoiceOrdinal.Third)
      " \"Third\" "
  Spec.it s "AnyChoice" $
    CommonSpec.assertCodec
      s
      ChoiceReading.codec
      ChoiceReading.AnyChoice
      " \"AnyChoice\" "
  Spec.it s "CandidateOwner" $
    CommonSpec.assertCodec
      s
      ChoiceReading.codec
      ChoiceReading.CandidateOwner
      " \"CandidateOwner\" "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ChoiceReading.codec
