{-# LANGUAGE Safe #-}

module Parun.Codec.ActivateWithoutPaying where

import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActivateWithoutPaying as ActivateWithoutPaying

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's ActivateWithoutPaying arm.
codec :: Codec.Codec ActivateWithoutPaying.ActivateWithoutPaying
codec =
  Fields.object $
    ActivateWithoutPaying.MkActivateWithoutPaying
      <$> Fields.required "cost" (Cost.codec Keyword.codec) ActivateWithoutPaying.cost
      <*> Fields.required "filter" (Filter.codec Keyword.codec) ActivateWithoutPaying.filter
