{-# LANGUAGE Safe #-}

module Parun.Codec.OpenSearchSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.OpenSearch as OpenSearch
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpenSearch as OpenSearch
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OpenSearch" $ do
  Spec.it s "MkOpenSearch" $
    CommonSpec.assertCodec
      s
      OpenSearch.codec
      (OpenSearch.MkOpenSearch (PlayerId.MkPlayerId 1) (PlayerId.MkPlayerId 2) (Just (Set.fromList [ObjectId.MkObjectId 3, ObjectId.MkObjectId 4])) (Set.singleton (ObjectId.MkObjectId 3)))
      " {\"searcher\":1,\"owner\":2,\"portion\":[3,4],\"found\":[3]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s OpenSearch.codec
