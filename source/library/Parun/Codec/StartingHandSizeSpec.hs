{-# LANGUAGE Safe #-}

module Parun.Codec.StartingHandSizeSpec where

import qualified Parun.Codec.StartingHandSize as StartingHandSize
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.StartingHandSize as StartingHandSize.Type

spec :: (Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StartingHandSize" $ do
  Spec.it s "a size and nothing else" $
    CommonSpec.assertCodec s StartingHandSize.codec (StartingHandSize.Type.MkStartingHandSize 5 Nothing) " {\"size\":5} "
  Spec.it s "a size on a condition" $
    CommonSpec.assertCodec s StartingHandSize.codec (StartingHandSize.Type.MkStartingHandSize 8 (Just (Condition.Any []))) " {\"condition\":{\"type\":\"Any\",\"value\":[]},\"size\":8} "
