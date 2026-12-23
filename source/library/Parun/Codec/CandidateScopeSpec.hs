{-# LANGUAGE Safe #-}

module Parun.Codec.CandidateScopeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CandidateScope as CandidateScope
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CandidateScope as CandidateScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CandidateScope" $ do
  Spec.it s "EveryCandidate" $
    CommonSpec.assertCodec
      s
      CandidateScope.codec
      CandidateScope.EveryCandidate
      " \"EveryCandidate\" "
  Spec.it s "SameController" $
    CommonSpec.assertCodec
      s
      CandidateScope.codec
      CandidateScope.SameController
      " \"SameController\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CandidateScope.codec
