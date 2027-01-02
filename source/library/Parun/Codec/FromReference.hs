{-# LANGUAGE Safe #-}

module Parun.Codec.FromReference where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.FromReference as FromReference

-- | A bare object keyed by the record's field names. The amount is omitted where
-- the filter names none, Parun.Codec.TargetSlot's posture for its own amount,
-- and the set and the pool where the pick is over every one.
codec :: Codec.Codec FromReference.FromReference
codec =
  Fields.object $
    FromReference.MkFromReference
      <$> Fields.required "filter" (Filter.codec Keyword.codec) FromReference.filter
      <*> Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) FromReference.amount
      <*> Fields.defaulted "set" Nothing (Common.maybe Common.text) FromReference.set
      <*> Fields.defaulted "pool" Nothing (Common.maybe Common.text) FromReference.pool
