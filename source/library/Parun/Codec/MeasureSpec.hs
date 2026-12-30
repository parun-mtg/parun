{-# LANGUAGE Safe #-}

module Parun.Codec.MeasureSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Measure as Measure
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Measure as Measure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Measure" $ do
  Spec.it s "PrintedToughness" $
    CommonSpec.assertCodec
      s
      Measure.codec
      Measure.PrintedToughness
      " \"PrintedToughness\" "
  Spec.it s "PrintedPower" $
    CommonSpec.assertCodec
      s
      Measure.codec
      Measure.PrintedPower
      " \"PrintedPower\" "
  Spec.it s "ManaValue" $
    CommonSpec.assertCodec
      s
      Measure.codec
      Measure.ManaValue
      " \"ManaValue\" "
  Spec.it s "TotalKeywordValue" $
    CommonSpec.assertCodec
      s
      Measure.codec
      (Measure.TotalKeywordValue KeywordFamily.Bushido)
      " {\"TotalKeywordValue\":\"Bushido\"} "
  -- Against the codec's arms, a list kept apart from Measure.every: a
  -- constructor in neither is one no card can write.
  Spec.it s "lists every constructor" $
    Spec.assertEq
      s
      (Set.fromList (fmap Measure.tagOf Measure.every))
      (Set.fromList (fmap (Text.unpack . Arm.tag) Measure.arms))
  Spec.it s "round trips every constructor" $ CommonSpec.assertValuesCodec s Measure.codec Measure.every
