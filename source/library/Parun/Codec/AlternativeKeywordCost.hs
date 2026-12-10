{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.AlternativeKeywordCost where

import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Types.Filter as Filter.Type

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.PlayerEffect's AlternativeKeywordCost arm.
-- `criterion` is defaulted to And [], any source; `onlyFirst` to Nothing,
-- every matching activation.
codec :: Codec.Codec AlternativeKeywordCost.AlternativeKeywordCost
codec = Fields.object $ do
  grantedBy <- Fields.required "grantedBy" (KeywordDesignator.codec Keyword.codec) AlternativeKeywordCost.grantedBy
  criterion <- Fields.defaulted "criterion" (Filter.Type.And []) (Filter.codec Keyword.codec) AlternativeKeywordCost.criterion
  onlyFirst <- Fields.defaulted "onlyFirst" Nothing (Common.maybe TurnScope.codec) AlternativeKeywordCost.onlyFirst
  cost <- Fields.required "cost" (Cost.codec Keyword.codec) AlternativeKeywordCost.cost
  pure
    AlternativeKeywordCost.MkAlternativeKeywordCost
      { AlternativeKeywordCost.grantedBy = grantedBy,
        AlternativeKeywordCost.criterion = criterion,
        AlternativeKeywordCost.onlyFirst = onlyFirst,
        AlternativeKeywordCost.cost = cost
      }
