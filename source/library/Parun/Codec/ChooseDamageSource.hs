{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseDamageSource where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource

-- | A bare object keyed by the record's field names, both required.
codec :: Codec.Codec ChooseDamageSource.ChooseDamageSource
codec =
  Fields.object $
    ChooseDamageSource.MkChooseDamageSource
      <$> Fields.required "filter" (Filter.codec Keyword.codec) ChooseDamageSource.filter
      <*> Fields.required "slot" SlotName.codec ChooseDamageSource.slot
