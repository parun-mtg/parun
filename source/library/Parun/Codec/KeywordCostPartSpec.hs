{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordCostPartSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeywordCostPart as KeywordCostPart
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeywordCostPart" $ do
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s KeywordCostPart.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s KeywordCostPart.codec
