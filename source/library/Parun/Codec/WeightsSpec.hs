{-# LANGUAGE Safe #-}

module Parun.Codec.WeightsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Weights as Weights
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Features as Features
import qualified Parun.Types.Weights as Weights

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Weights" $ do
  Spec.it s "each side's weight of each feature" $
    CommonSpec.assertCodec s Weights.codec Weights.MkWeights {Weights.ours = Features.MkFeatures 1 2 3 4 5 6 11, Weights.theirs = Features.MkFeatures (-1) 0 7 8 9 10 12} " {\"ours\":{\"life\":1,\"hand\":2,\"power\":3,\"toughness\":4,\"lands\":5,\"permanents\":6,\"manaSources\":11},\"theirs\":{\"life\":-1,\"hand\":0,\"power\":7,\"toughness\":8,\"lands\":9,\"permanents\":10,\"manaSources\":12}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Weights.codec
