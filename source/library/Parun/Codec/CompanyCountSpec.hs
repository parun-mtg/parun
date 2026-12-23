{-# LANGUAGE Safe #-}

module Parun.Codec.CompanyCountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CompanyCount as CompanyCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CompanyCount as CompanyCount

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CompanyCount" $ do
  Spec.it s "AtLeastOthers carries its count" $
    CommonSpec.assertCodec s CompanyCount.codec (CompanyCount.AtLeastOthers 2) " {\"type\":\"AtLeastOthers\",\"value\":2} "
  Spec.it s "NoOthers" $
    CommonSpec.assertCodec s CompanyCount.codec CompanyCount.NoOthers " {\"type\":\"NoOthers\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CompanyCount.codec
