{-# LANGUAGE Safe #-}

module Parun.Codec.MeasureSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Measure as Measure
import qualified Parun.Extra.Generics as Generics
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Measure as Measure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Measure" $ do
  Spec.it s "ManaValue" $
    Common.assertCodec
      s
      Measure.codec
      Measure.ManaValue
      " \"ManaValue\" "
  Spec.it s "TotalKeywordValue" $
    Common.assertCodec
      s
      Measure.codec
      (Measure.TotalKeywordValue KeywordFamily.Bushido)
      " {\"TotalKeywordValue\":\"Bushido\"} "
  Spec.it s "round trips every constructor" $ Common.assertValuesCodec s Measure.codec Generics.every
  Spec.it s "has a schema" $ Common.assertHasSchema s Measure.codec
