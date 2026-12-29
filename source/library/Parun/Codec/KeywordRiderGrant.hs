{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordRiderGrant where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.RiderClause as RiderClause
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.KeywordRiderGrant as KeywordRiderGrant

codec :: Codec.Codec KeywordRiderGrant.KeywordRiderGrant
codec =
  Fields.object $
    KeywordRiderGrant.MkKeywordRiderGrant
      <$> Fields.required "abilities" (KeywordDesignator.codec Keyword.codec) KeywordRiderGrant.abilities
      <*> Fields.required "relaxes" RiderClause.codec KeywordRiderGrant.relaxes
      <*> Fields.required "permanents" (Filter.codec Keyword.codec) KeywordRiderGrant.permanents
