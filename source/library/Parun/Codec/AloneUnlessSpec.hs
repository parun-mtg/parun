{-# LANGUAGE Safe #-}

module Parun.Codec.AloneUnlessSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AloneUnless as AloneUnless
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.CompanyCount as CompanyCount
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AloneUnless" $ do
  -- CR 506.5's plain "alone": no key, which is how Bonded Construct's file
  -- already reads.
  Spec.it s "MkAloneUnless, alongside elided" $
    CommonSpec.assertCodec
      s
      AloneUnless.codec
      (AloneUnless.MkAloneUnless Affected.Attached Nothing (CompanyCount.AtLeastOthers 1) Nothing Nothing)
      " {\"affected\":{\"type\":\"Attached\"}} "
  Spec.it s "MkAloneUnless, alongside written" $
    CommonSpec.assertCodec
      s
      AloneUnless.codec
      ( AloneUnless.MkAloneUnless
          { AloneUnless.affected = Affected.Matching Filter.IsSource,
            AloneUnless.alongside = Just (Filter.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.OfSource Measure.Power))),
            AloneUnless.others = CompanyCount.AtLeastOthers 1,
            AloneUnless.unless = Nothing,
            AloneUnless.name = Nothing
          }
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"alongside\":{\"type\":\"Measures\",\"value\":{\"measure\":\"Power\",\"comparison\":\"GreaterThan\",\"operand\":{\"type\":\"OfSource\",\"value\":\"Power\"}}}} "
  Spec.it s "MkAloneUnless, a count of others written" $
    CommonSpec.assertCodec
      s
      AloneUnless.codec
      (AloneUnless.MkAloneUnless Affected.Attached Nothing (CompanyCount.AtLeastOthers 2) Nothing Nothing)
      " {\"affected\":{\"type\":\"Attached\"},\"others\":{\"type\":\"AtLeastOthers\",\"value\":2}} "
  Spec.it s "MkAloneUnless, no others written" $
    CommonSpec.assertCodec
      s
      AloneUnless.codec
      (AloneUnless.MkAloneUnless Affected.Attached Nothing CompanyCount.NoOthers Nothing Nothing)
      " {\"affected\":{\"type\":\"Attached\"},\"others\":{\"type\":\"NoOthers\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AloneUnless.codec
