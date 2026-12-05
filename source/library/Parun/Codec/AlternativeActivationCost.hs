{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.AlternativeActivationCost where

import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AlternativeActivationCost as AlternativeActivationCost
import qualified Parun.Types.Filter as Filter.Type

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.PlayerEffect's AlternativeActivationCost arm.
-- `criterion` is defaulted to And [], any source; `onlyFirst` to Nothing,
-- every matching activation.
codec :: Codec.Codec AlternativeActivationCost.AlternativeActivationCost
codec = Fields.object $ do
  grantedBy <- Fields.required "grantedBy" (KeywordDesignator.codec Keyword.codec) AlternativeActivationCost.grantedBy
  criterion <- Fields.defaulted "criterion" (Filter.Type.And []) (Filter.codec Keyword.codec) AlternativeActivationCost.criterion
  onlyFirst <- Fields.defaulted "onlyFirst" Nothing (Common.maybe TurnScope.codec) AlternativeActivationCost.onlyFirst
  cost <- Fields.required "cost" (Cost.codec Keyword.codec) AlternativeActivationCost.cost
  pure
    AlternativeActivationCost.MkAlternativeActivationCost
      { AlternativeActivationCost.grantedBy = grantedBy,
        AlternativeActivationCost.criterion = criterion,
        AlternativeActivationCost.onlyFirst = onlyFirst,
        AlternativeActivationCost.cost = cost
      }
