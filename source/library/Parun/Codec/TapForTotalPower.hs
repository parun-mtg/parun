{-# LANGUAGE Safe #-}

module Parun.Codec.TapForTotalPower where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.TapKeyword as TapKeyword
import qualified Parun.Codec.TotalPowerAct as TotalPowerAct
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TotalPowerAct as TotalPowerAct.Type

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464). The keyword codec is a PARAMETER; see
-- Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (TapForTotalPower.TapForTotalPower keyword)
codec keywordCodec =
  Fields.object $
    TapForTotalPower.MkTapForTotalPower
      <$> Fields.required "totalPower" Common.natural TapForTotalPower.totalPower
      <*> Fields.required "whichPermanents" (Filter.codec keywordCodec) TapForTotalPower.whichPermanents
      <*> Fields.defaulted "keywordCost" Nothing (Common.maybe TapKeyword.codec) TapForTotalPower.keywordCost
      <*> Fields.defaulted "act" TotalPowerAct.Type.Tap TotalPowerAct.codec TapForTotalPower.act
