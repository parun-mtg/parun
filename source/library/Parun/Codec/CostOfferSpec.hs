{-# LANGUAGE Safe #-}

module Parun.Codec.CostOfferSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostOffer as CostOffer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostOffer as CostOffer.Type
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostOffer" $ do
  Spec.it s "ByKeyword" $
    CommonSpec.assertCodec
      s
      CostOffer.codec
      (CostOffer.Type.ByKeyword (KeywordDesignator.OfFamily KeywordFamily.Blitz))
      " {\"type\":\"ByKeyword\",\"value\":{\"type\":\"OfFamily\",\"value\":\"Blitz\"}} "
  Spec.it s "ByNoKeyword" $
    CommonSpec.assertCodec s CostOffer.codec CostOffer.Type.ByNoKeyword " {\"type\":\"ByNoKeyword\"} "
  Spec.it s "Arming" $
    CommonSpec.assertCodec s CostOffer.codec CostOffer.Type.Arming " {\"type\":\"Arming\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CostOffer.codec
