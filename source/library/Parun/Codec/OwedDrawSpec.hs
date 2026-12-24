{-# LANGUAGE Safe #-}

module Parun.Codec.OwedDrawSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.OwedDraw as OwedDraw
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OwedDraw as OwedDraw
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OwedDraw" $ do
  Spec.it s "caused by nothing" $
    CommonSpec.assertCodec s OwedDraw.codec (OwedDraw.MkOwedDraw (PlayerId.MkPlayerId 1) 2 Nothing Set.empty) " {\"player\":1,\"count\":2} "
  Spec.it s "caused by an ability, a replacement spent" $
    CommonSpec.assertCodec
      s
      OwedDraw.codec
      (OwedDraw.MkOwedDraw (PlayerId.MkPlayerId 1) 2 (Just (Cause.MkCause (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) Nothing Nothing)) (Set.singleton (CandidateId.OfFloating (FloatingCandidate.MkFloatingCandidate (ObjectId.MkObjectId 4) (Timestamp.MkTimestamp 5)))))
      " {\"player\":1,\"count\":2,\"cause\":{\"controller\":0,\"source\":7},\"spent\":[{\"type\":\"OfFloating\",\"value\":{\"source\":4,\"timestamp\":5}}]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s OwedDraw.codec
