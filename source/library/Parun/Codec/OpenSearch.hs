{-# LANGUAGE Safe #-}

module Parun.Codec.OpenSearch where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.OpenSearch as OpenSearch

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec OpenSearch.OpenSearch
codec =
  Fields.object $
    OpenSearch.MkOpenSearch
      <$> Fields.required "searcher" PlayerId.codec OpenSearch.searcher
      <*> Fields.required "owner" PlayerId.codec OpenSearch.owner
      <*> Fields.required "portion" (Common.maybe (Common.set ObjectId.codec)) OpenSearch.portion
      <*> Fields.required "found" (Common.set ObjectId.codec) OpenSearch.found
