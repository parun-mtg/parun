{-# LANGUAGE Safe #-}

module Parun.Codec.OtherCandidatesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OtherCandidates as OtherCandidates
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.OtherCandidates as OtherCandidates

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OtherCandidates" $ do
  Spec.it s "MkOtherCandidates" $
    CommonSpec.assertCodec
      s
      OtherCandidates.codec
      (OtherCandidates.MkOtherCandidates Measure.Power CandidateScope.SameController)
      " {\"measure\":\"Power\",\"scope\":\"SameController\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s OtherCandidates.codec
